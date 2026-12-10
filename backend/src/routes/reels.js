const express = require('express');
const db = require('../db');
const auth = require('../middleware/auth');
const { videoUpload, verifyUploadedVideo } = require('../middleware/upload');

const router = express.Router();

const REEL_SELECT = `
  SELECT
    r.id, r.user_id, r.video_url, r.poster_url, r.caption, r.audio_title, r.duration_sec, r.created_at,
    u.username, u.full_name, u.avatar_url,
    (SELECT COUNT(*) FROM reel_likes rl WHERE rl.reel_id = r.id) AS likes_count,
    (SELECT COUNT(*) FROM reel_comments rc WHERE rc.reel_id = r.id) AS comments_count,
    EXISTS(SELECT 1 FROM reel_likes rl WHERE rl.reel_id = r.id AND rl.user_id = ?) AS is_liked
  FROM reels r
  JOIN users u ON u.id = r.user_id
`;

function formatReel(row) {
  return {
    id: row.id,
    user_id: row.user_id,
    video_url: row.video_url,
    poster_url: row.poster_url,
    caption: row.caption,
    audio_title: row.audio_title,
    duration_sec: Number(row.duration_sec || 15),
    created_at: row.created_at,
    likes_count: Number(row.likes_count || 0),
    comments_count: Number(row.comments_count || 0),
    is_liked: Boolean(row.is_liked),
    author: {
      id: row.user_id,
      username: row.username,
      full_name: row.full_name,
      avatar_url: row.avatar_url,
    },
  };
}

router.get('/', auth, (req, res) => {
  const limit = Math.min(Math.max(Number(req.query.limit) || 15, 1), 40);
  const offset = Math.max(Number(req.query.offset) || 0, 0);

  const rows = db
    .prepare(`${REEL_SELECT} ORDER BY r.created_at DESC, r.id DESC LIMIT ? OFFSET ?`)
    .all(req.user.id, limit, offset);

  res.json({ reels: rows.map(formatReel) });
});

router.post('/', auth, videoUpload.single('video'), verifyUploadedVideo, (req, res) => {
  const caption = String((req.body && req.body.caption) || '').trim().slice(0, 500);
  const audioTitle = String((req.body && req.body.audio_title) || 'Original Audio')
    .trim()
    .slice(0, 120);

  if (!req.file) {
    return res.status(400).json({ error: 'A video file (MP4/WebM/MOV) is required' });
  }

  const videoUrl = `/uploads/${req.file.filename}`;
  const posterUrl = '/uploads/sample-reel-1.png';

  const result = db
    .prepare(
      'INSERT INTO reels (user_id, video_url, poster_url, caption, audio_title) VALUES (?, ?, ?, ?, ?)'
    )
    .run(req.user.id, videoUrl, posterUrl, caption, audioTitle);

  const row = db
    .prepare(`${REEL_SELECT} WHERE r.id = ?`)
    .get(req.user.id, result.lastInsertRowid);

  res.status(201).json({ reel: formatReel(row) });
});

router.post('/:id/like', auth, (req, res) => {
  const reelId = Number(req.params.id);
  const exists = db.prepare('SELECT id FROM reels WHERE id = ?').get(reelId);
  if (!exists) return res.status(404).json({ error: 'Reel not found' });

  const liked = db
    .prepare('SELECT 1 FROM reel_likes WHERE user_id = ? AND reel_id = ?')
    .get(req.user.id, reelId);

  if (liked) {
    db.prepare('DELETE FROM reel_likes WHERE user_id = ? AND reel_id = ?').run(req.user.id, reelId);
  } else {
    db.prepare('INSERT OR IGNORE INTO reel_likes (user_id, reel_id) VALUES (?, ?)').run(
      req.user.id,
      reelId
    );
  }

  const { count } = db
    .prepare('SELECT COUNT(*) AS count FROM reel_likes WHERE reel_id = ?')
    .get(reelId);

  res.json({ liked: !liked, likes_count: Number(count) });
});

router.get('/:id/comments', auth, (req, res) => {
  const reelId = Number(req.params.id);
  const exists = db.prepare('SELECT id FROM reels WHERE id = ?').get(reelId);
  if (!exists) return res.status(404).json({ error: 'Reel not found' });

  const rows = db
    .prepare(
      `SELECT rc.id, rc.reel_id, rc.user_id, rc.content, rc.created_at,
              u.username, u.full_name, u.avatar_url
       FROM reel_comments rc
       JOIN users u ON u.id = rc.user_id
       WHERE rc.reel_id = ?
       ORDER BY rc.created_at ASC, rc.id ASC`
    )
    .all(reelId);

  res.json({
    comments: rows.map((r) => ({
      id: r.id,
      post_id: r.reel_id,
      user_id: r.user_id,
      content: r.content,
      created_at: r.created_at,
      author: {
        id: r.user_id,
        username: r.username,
        full_name: r.full_name,
        avatar_url: r.avatar_url,
      },
    })),
  });
});

router.post('/:id/comments', auth, (req, res) => {
  const reelId = Number(req.params.id);
  const content = String((req.body && req.body.content) || '').trim().slice(0, 500);
  if (!content) return res.status(400).json({ error: 'Comment content is required' });

  const exists = db.prepare('SELECT id FROM reels WHERE id = ?').get(reelId);
  if (!exists) return res.status(404).json({ error: 'Reel not found' });

  const result = db
    .prepare('INSERT INTO reel_comments (reel_id, user_id, content) VALUES (?, ?, ?)')
    .run(reelId, req.user.id, content);

  const row = db
    .prepare(
      `SELECT rc.id, rc.reel_id, rc.user_id, rc.content, rc.created_at,
              u.username, u.full_name, u.avatar_url
       FROM reel_comments rc
       JOIN users u ON u.id = rc.user_id
       WHERE rc.id = ?`
    )
    .get(result.lastInsertRowid);

  res.status(201).json({
    comment: {
      id: row.id,
      post_id: row.reel_id,
      user_id: row.user_id,
      content: row.content,
      created_at: row.created_at,
      author: {
        id: row.user_id,
        username: row.username,
        full_name: row.full_name,
        avatar_url: row.avatar_url,
      },
    },
  });
});

module.exports = router;
