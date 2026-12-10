const fs = require('fs');
const path = require('path');
const zlib = require('zlib');
const bcrypt = require('bcryptjs');
const db = require('./db');
const { UPLOAD_DIR } = require('./config');

fs.mkdirSync(UPLOAD_DIR, { recursive: true });

// Minimal pure-Node PNG generator (produces real PNG images that Flutter Image.network renders natively)
function crc32(buf) {
  let c = 0xffffffff;
  for (let i = 0; i < buf.length; i++) {
    c ^= buf[i];
    for (let k = 0; k < 8; k++) {
      c = (c >>> 1) ^ (0xedb88320 & -(c & 1));
    }
  }
  return (c ^ 0xffffffff) >>> 0;
}

function pngChunk(type, data) {
  const len = Buffer.alloc(4);
  len.writeUInt32BE(data.length, 0);
  const typeBuf = Buffer.from(type, 'ascii');
  const crcBuf = Buffer.alloc(4);
  crcBuf.writeUInt32BE(crc32(Buffer.concat([typeBuf, data])), 0);
  return Buffer.concat([len, typeBuf, data, crcBuf]);
}

function writeGradientPng(filename, width, height, c1, c2) {
  const raw = Buffer.alloc((width * 3 + 1) * height);
  for (let y = 0; y < height; y++) {
    const rowStart = y * (width * 3 + 1);
    raw[rowStart] = 0; // filter type 0
    for (let x = 0; x < width; x++) {
      const t = (x / width + y / height) / 2;
      const idx = rowStart + 1 + x * 3;
      raw[idx] = Math.round(c1[0] + (c2[0] - c1[0]) * t);
      raw[idx + 1] = Math.round(c1[1] + (c2[1] - c1[1]) * t);
      raw[idx + 2] = Math.round(c1[2] + (c2[2] - c1[2]) * t);
    }
  }

  const signature = Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]);
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(width, 0);
  ihdr.writeUInt32BE(height, 4);
  ihdr[8] = 8; // bit depth
  ihdr[9] = 2; // RGB
  ihdr[10] = 0;
  ihdr[11] = 0;
  ihdr[12] = 0;

  const idat = zlib.deflateSync(raw);
  const png = Buffer.concat([
    signature,
    pngChunk('IHDR', ihdr),
    pngChunk('IDAT', idat),
    pngChunk('IEND', Buffer.alloc(0)),
  ]);

  fs.writeFileSync(path.join(UPLOAD_DIR, filename), png);
  return `/uploads/${filename}`;
}

function seed() {
  // Generate sample PNG assets
  const avatarDefault = writeGradientPng('avatar-default.png', 120, 120, [131, 58, 180], [253, 29, 29]);
  const avatarMinh = writeGradientPng('avatar-minh.png', 120, 120, [64, 93, 230], [225, 48, 108]);
  const avatarLinh = writeGradientPng('avatar-linh.png', 120, 120, [252, 175, 69], [247, 119, 55]);
  const avatarKhoa = writeGradientPng('avatar-khoa.png', 120, 120, [16, 185, 129], [59, 130, 246]);

  const postImg1 = writeGradientPng('sample-post-1.png', 480, 480, [255, 126, 95], [254, 180, 123]);
  const postImg2 = writeGradientPng('sample-post-2.png', 480, 480, [67, 206, 162], [24, 90, 157]);
  const postImg3 = writeGradientPng('sample-post-3.png', 480, 480, [131, 58, 180], [252, 176, 69]);
  const storyImg1 = writeGradientPng('sample-story-1.png', 360, 640, [245, 96, 64], [193, 53, 132]);
  const storyImg2 = writeGradientPng('sample-story-2.png', 360, 640, [56, 189, 248], [99, 102, 241]);
  const reelPoster1 = writeGradientPng('sample-reel-1.png', 360, 640, [255, 65, 108], [255, 75, 43]);
  const reelPoster2 = writeGradientPng('sample-reel-2.png', 360, 640, [15, 32, 39], [44, 83, 100]);
  const reelPoster3 = writeGradientPng('sample-reel-3.png', 360, 640, [142, 45, 226], [74, 0, 224]);

  function seedReelsIfEmpty() {
    const reelCount = db.prepare('SELECT COUNT(*) AS count FROM reels').get();
    if (reelCount.count > 0) return;
    const users = db.prepare('SELECT id FROM users ORDER BY id ASC LIMIT 3').all();
    if (users.length === 0) return;
    const id1 = users[0].id;
    const id2 = (users[1] || users[0]).id;
    const id3 = (users[2] || users[0]).id;

    const insertReel = db.prepare(
      'INSERT INTO reels (user_id, video_url, poster_url, caption, audio_title, duration_sec) VALUES (?, ?, ?, ?, ?, ?)'
    );
    const r1 = insertReel.run(
      id2,
      '',
      reelPoster1,
      'Hoang hon Sai Gon tu tang thuong #reels #saigon #chill',
      'Lo-fi Sai Gon Beats - linh.photo',
      15
    ).lastInsertRowid;
    const r2 = insertReel.run(
      id3,
      '',
      reelPoster2,
      '15 giay di dao bien My Khe buoi sang som #travel #danang',
      'Ocean Waves Acoustic - khoa.travel',
      15
    ).lastInsertRowid;
    insertReel.run(
      id1,
      '',
      reelPoster3,
      'Demo Instagram Lite: luot Reels & nhan tin DM sieu muot! #flutter',
      'Original Audio - minh.dev',
      12
    );

    db.prepare('INSERT OR IGNORE INTO reel_likes (user_id, reel_id) VALUES (?, ?)').run(id1, r1);
    db.prepare('INSERT OR IGNORE INTO reel_likes (user_id, reel_id) VALUES (?, ?)').run(id3, r1);
    db.prepare('INSERT OR IGNORE INTO reel_likes (user_id, reel_id) VALUES (?, ?)').run(id1, r2);
    db.prepare('INSERT INTO reel_comments (reel_id, user_id, content) VALUES (?, ?, ?)').run(
      r1,
      id1,
      'Goc quay dep qua!'
    );
  }

  const existing = db.prepare('SELECT COUNT(*) AS count FROM users').get();
  if (existing.count > 0) {
    seedReelsIfEmpty();
    console.log('Database already seeded. Generated sample PNG assets.');
    return;
  }

  const hash = bcrypt.hashSync('123456', 10);

  const insertUser = db.prepare(
    'INSERT INTO users (username, email, password_hash, full_name, bio, avatar_url) VALUES (?, ?, ?, ?, ?, ?)'
  );

  const u1 = insertUser.run(
    'minh.dev',
    'minh@demo.com',
    hash,
    'Minh Nguyen',
    'Flutter & Coffee lover | Sai Gon',
    avatarMinh
  ).lastInsertRowid;

  const u2 = insertUser.run(
    'linh.photo',
    'linh@demo.com',
    hash,
    'Linh Tran',
    'Street photography & sunsets',
    avatarLinh
  ).lastInsertRowid;

  const u3 = insertUser.run(
    'khoa.travel',
    'khoa@demo.com',
    hash,
    'Khoa Le',
    'Exploring Vietnam one trip at a time',
    avatarKhoa
  ).lastInsertRowid;

  const insertPost = db.prepare('INSERT INTO posts (user_id, image_url, caption) VALUES (?, ?, ?)');
  const p1 = insertPost.run(u2, postImg1, 'Hoang hon chieu nay dep qua moi nguoi oi! #sunset #saigon').lastInsertRowid;
  const p2 = insertPost.run(u3, postImg2, 'Bien xanh nang vang o Da Nang. Cuoi tuan thu gian nao!').lastInsertRowid;
  const p3 = insertPost.run(u1, postImg3, 'Vua code xong Instagram Lite ban dau tien voi Flutter + Node.js!').lastInsertRowid;

  // Likes & Saves
  db.prepare('INSERT OR IGNORE INTO post_likes (user_id, post_id) VALUES (?, ?)').run(u1, p1);
  db.prepare('INSERT OR IGNORE INTO post_likes (user_id, post_id) VALUES (?, ?)').run(u3, p1);
  db.prepare('INSERT OR IGNORE INTO post_likes (user_id, post_id) VALUES (?, ?)').run(u1, p2);
  db.prepare('INSERT OR IGNORE INTO post_likes (user_id, post_id) VALUES (?, ?)').run(u2, p3);
  db.prepare('INSERT OR IGNORE INTO post_saves (user_id, post_id) VALUES (?, ?)').run(u1, p1);

  // Comments
  const insertComment = db.prepare('INSERT INTO comments (post_id, user_id, content) VALUES (?, ?, ?)');
  insertComment.run(p1, u1, 'Mau troi dinh thiet su!');
  insertComment.run(p1, u3, 'Chup o goc nao vay Linh?');
  insertComment.run(p3, u2, 'App nhe va muot qua!');

  // Active 24h Stories
  const insertStory = db.prepare(
    "INSERT INTO stories (user_id, image_url, caption, expires_at) VALUES (?, ?, ?, datetime('now', '+24 hours'))"
  );
  insertStory.run(u2, storyImg1, 'Ca phe sang cung ban be');
  insertStory.run(u3, storyImg2, 'Check-in bai bien My Khe');

  // Sample Direct Messages
  const insertMsg = db.prepare('INSERT INTO messages (sender_id, receiver_id, content) VALUES (?, ?, ?)');
  insertMsg.run(u2, u1, 'Chao Minh! App Instagram Lite chay thu chua?');
  insertMsg.run(u1, u2, 'Chao Linh, chay ngon roi ne, co ca Stories 24h va nhan tin realtime luon!');
  insertMsg.run(u3, u1, 'Cuoi tuan nay di cafe khong ban?');

  seedReelsIfEmpty();

  console.log('Seeded Instagram Lite database successfully!');
  console.log('Demo accounts (password: 123456): minh.dev, linh.photo, khoa.travel');
  void avatarDefault;
}

if (require.main === module) {
  seed();
}

module.exports = seed;
