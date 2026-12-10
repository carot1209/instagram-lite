const express = require('express');
const db = require('../db');
const auth = require('../middleware/auth');
const { imageUpload, verifyUploadedImage } = require('../middleware/upload');

const router = express.Router();

function enrichPost(row, currentUserId) {
  return {
    id: row.id,
    user_id: row.user_id,
    image_url: row.image_url,
    caption: row.caption,
    created_at: row.created_at,
    likes_count: Number(row.likes_count || 0),
    comments_count: Number(row.comments_count || 0),
    is_liked: Boolean(row.is_liked),
    is_saved: Boolean(row.is_saved),
    author: {
      id: row.user_id,
      username: row.username,
      full_name: row.full_name,
      avatar_url: row.avatar_url,
    },
  };
}

const POST_SELECT = `
  SELECT
    p.id, p.user_id, p.image_url, p.caption, p.created_at,
    u.username, u.full_name, u.avatar_url,
    (SELECT COUNT(*) FROM post_likes pl WHERE pl.post_id = p.id) AS likes_count,
    (SELECT COUNT(*) FROM comments c WHERE c.post_id = p.id) AS comments_count,
    EXISTS(SELECT 1 FROM post_likes pl WHERE pl.post_id = p.id AND pl.user_id = ?) AS is_liked,
    EXISTS(SELECT 1 FROM post_saves ps WHERE ps.post_id = p.id AND ps.user_id = ?) AS is_saved
  FROM posts p
  JOIN users u ON u.id = p.user_id
`;

router.get('/', auth, (req, res) => {
  const limit = Math.min(Math.max(Number(req.query.limit) || 20, 1), 50);
  const offset = Math.max(Number(req.query.offset) || 0, 0);

  const rows = db
    .prepare(`${POST_SELECT} ORDER BY p.created_at DESC, p.id DESC LIMIT ? OFFSET ?`)
    .all(req.user.id, req.user.id, limit, offset);

  res.json({ posts: rows.map((r) => enrichPost(r, req.user.id)) });
});

router.get('/saved', auth, (req, res) => {
  const rows = db
    .prepare(
      `${POST_SELECT}
       JOIN post_saves my_save ON my_save.post_id = p.id AND my_save.user_id = ?
       ORDER BY my_save.created_at DESC`
    )
    .all(req.user.id, req.user.id, req.user.id);

  res.json({ posts: rows.map((r) => enrichPost(r, req.user.id)) });
});

router.post('/', auth, imageUpload.single('image'), verifyUploadedImage, (req, res) => {
  const caption = String((req.body && req.body.caption) || '').trim().slice(0, 1000);
  if (!req.file) {
    return res.status(400).json({ error: 'An image file (JPEG/PNG/WebP/GIF) is required' });
  }
  const imageUrl = `/uploads/${req.file.filename}`;

  const result = db
    .prepare('INSERT INTO posts (user_id, image_url, caption) VALUES (?, ?, ?)')
    .run(req.user.id, imageUrl, caption);

  const row = db
    .prepare(`${POST_SELECT} WHERE p.id = ?`)
    .get(req.user.id, req.user.id, result.lastInsertRowid);

  res.status(201).json({ post: enrichPost(row, req.user.id) });
});

router.delete('/:id', auth, (req, res) => {
  const postId = Number(req.params.id);
  const post = db.prepare('SELECT id, user_id FROM posts WHERE id = ?').get(postId);
  if (!post) return res.status(404).json({ error: 'Post not found' });
  if (post.user_id !== req.user.id) return res.status(403).json({ error: 'Forbidden' });

  db.prepare('DELETE FROM posts WHERE id = ?').run(postId);
  res.json({ deleted: true, id: postId });
});

router.post('/:id/like', auth, (req, res) => {
  const postId = Number(req.params.id);
  const exists = db.prepare('SELECT id FROM posts WHERE id = ?').get(postId);
  if (!exists) return res.status(404).json({ error: 'Post not found' });

  const liked = db
    .prepare('SELECT 1 FROM post_likes WHERE user_id = ? AND post_id = ?')
    .get(req.user.id, postId);

  if (liked) {
    db.prepare('DELETE FROM post_likes WHERE user_id = ? AND post_id = ?').run(req.user.id, postId);
  } else {
    db.prepare('INSERT OR IGNORE INTO post_likes (user_id, post_id) VALUES (?, ?)').run(
      req.user.id,
      postId
    );
  }

  const { count } = db
    .prepare('SELECT COUNT(*) AS count FROM post_likes WHERE post_id = ?')
    .get(postId);

  res.json({ liked: !liked, likes_count: Number(count) });
});

router.post('/:id/save', auth, (req, res) => {
  const postId = Number(req.params.id);
  const exists = db.prepare('SELECT id FROM posts WHERE id = ?').get(postId);
  if (!exists) return res.status(404).json({ error: 'Post not found' });

  const saved = db
    .prepare('SELECT 1 FROM post_saves WHERE user_id = ? AND post_id = ?')
    .get(req.user.id, postId);

  if (saved) {
    db.prepare('DELETE FROM post_saves WHERE user_id = ? AND post_id = ?').run(req.user.id, postId);
  } else {
    db.prepare('INSERT OR IGNORE INTO post_saves (user_id, post_id) VALUES (?, ?)').run(
      req.user.id,
      postId
    );
  }

  res.json({ saved: !saved });
});

router.get('/:id/comments', auth, (req, res) => {
  const postId = Number(req.params.id);
  const exists = db.prepare('SELECT id FROM posts WHERE id = ?').get(postId);
  if (!exists) return res.status(404).json({ error: 'Post not found' });

  const rows = db
    .prepare(
      `SELECT c.id, c.post_id, c.user_id, c.content, c.created_at,
              u.username, u.full_name, u.avatar_url
       FROM comments c
       JOIN users u ON u.id = c.user_id
       WHERE c.post_id = ?
       ORDER BY c.created_at ASC, c.id ASC`
    )
    .all(postId);

  const comments = rows.map((r) => ({
    id: r.id,
    post_id: r.post_id,
    user_id: r.user_id,
    content: r.content,
    created_at: r.created_at,
    author: {
      id: r.user_id,
      username: r.username,
      full_name: r.full_name,
      avatar_url: r.avatar_url,
    },
  }));

  res.json({ comments });
});

router.post('/:id/comments', auth, (req, res) => {
  const postId = Number(req.params.id);
  const content = String((req.body && req.body.content) || '').trim().slice(0, 500);
  if (!content) return res.status(400).json({ error: 'Comment content is required' });

  const exists = db.prepare('SELECT id FROM posts WHERE id = ?').get(postId);
  if (!exists) return res.status(404).json({ error: 'Post not found' });

  const result = db
    .prepare('INSERT INTO comments (post_id, user_id, content) VALUES (?, ?, ?)')
    .run(postId, req.user.id, content);

  const row = db
    .prepare(
      `SELECT c.id, c.post_id, c.user_id, c.content, c.created_at,
              u.username, u.full_name, u.avatar_url
       FROM comments c
       JOIN users u ON u.id = c.user_id
       WHERE c.id = ?`
    )
    .get(result.lastInsertRowid);

  res.status(201).json({
    comment: {
      id: row.id,
      post_id: row.post_id,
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
