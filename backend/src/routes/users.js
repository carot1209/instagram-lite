const express = require('express');
const db = require('../db');
const auth = require('../middleware/auth');

const router = express.Router();

// Search or list users
router.get('/', auth, (req, res) => {
  const q = String(req.query.q || '').trim().toLowerCase();
  let users;
  if (q) {
    const pattern = `%${q}%`;
    users = db
      .prepare(
        `SELECT id, username, full_name, bio, avatar_url
         FROM users
         WHERE LOWER(username) LIKE ? OR LOWER(full_name) LIKE ?
         ORDER BY username ASC
         LIMIT 30`
      )
      .all(pattern, pattern);
  } else {
    users = db
      .prepare('SELECT id, username, full_name, bio, avatar_url FROM users ORDER BY username ASC LIMIT 30')
      .all();
  }
  res.json({ users });
});

// Update current user profile
router.patch('/me', auth, (req, res) => {
  const fullName =
    req.body && req.body.full_name !== undefined ? String(req.body.full_name).trim() : req.user.full_name;
  const bio = req.body && req.body.bio !== undefined ? String(req.body.bio).trim() : req.user.bio;

  db.prepare('UPDATE users SET full_name = ?, bio = ? WHERE id = ?').run(fullName, bio, req.user.id);
  const user = db
    .prepare('SELECT id, username, email, full_name, bio, avatar_url, created_at FROM users WHERE id = ?')
    .get(req.user.id);

  res.json({ user });
});

// Get user profile + posts
router.get('/:id', auth, (req, res) => {
  const userId = Number(req.params.id);
  const user = db
    .prepare('SELECT id, username, full_name, bio, avatar_url, created_at FROM users WHERE id = ?')
    .get(userId);
  if (!user) return res.status(404).json({ error: 'User not found' });

  const posts = db
    .prepare(
      `SELECT
         p.id, p.user_id, p.image_url, p.caption, p.created_at,
         (SELECT COUNT(*) FROM post_likes pl WHERE pl.post_id = p.id) AS likes_count,
         (SELECT COUNT(*) FROM comments c WHERE c.post_id = p.id) AS comments_count,
         EXISTS(SELECT 1 FROM post_likes pl WHERE pl.post_id = p.id AND pl.user_id = ?) AS is_liked,
         EXISTS(SELECT 1 FROM post_saves ps WHERE ps.post_id = p.id AND ps.user_id = ?) AS is_saved
       FROM posts p
       WHERE p.user_id = ?
       ORDER BY p.created_at DESC, p.id DESC`
    )
    .all(req.user.id, req.user.id, userId)
    .map((p) => ({
      ...p,
      likes_count: Number(p.likes_count || 0),
      comments_count: Number(p.comments_count || 0),
      is_liked: Boolean(p.is_liked),
      is_saved: Boolean(p.is_saved),
      author: {
        id: user.id,
        username: user.username,
        full_name: user.full_name,
        avatar_url: user.avatar_url,
      },
    }));

  res.json({ user, posts, posts_count: posts.length });
});

module.exports = router;
