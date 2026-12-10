const express = require('express');
const db = require('../db');
const auth = require('../middleware/auth');
const { imageUpload, verifyUploadedImage } = require('../middleware/upload');

const router = express.Router();

// Get active stories (within 24h) grouped by user
router.get('/', auth, (req, res) => {
  const rows = db
    .prepare(
      `SELECT s.id, s.user_id, s.image_url, s.caption, s.created_at, s.expires_at,
              u.username, u.full_name, u.avatar_url,
              EXISTS(SELECT 1 FROM story_views sv WHERE sv.story_id = s.id AND sv.user_id = ?) AS is_viewed
       FROM stories s
       JOIN users u ON u.id = s.user_id
       WHERE s.expires_at > datetime('now')
       ORDER BY s.created_at ASC`
    )
    .all(req.user.id);

  const groupsMap = new Map();
  for (const r of rows) {
    if (!groupsMap.has(r.user_id)) {
      groupsMap.set(r.user_id, {
        user: {
          id: r.user_id,
          username: r.username,
          full_name: r.full_name,
          avatar_url: r.avatar_url,
        },
        has_unseen: false,
        stories: [],
      });
    }
    const group = groupsMap.get(r.user_id);
    const isViewed = Boolean(r.is_viewed);
    if (!isViewed) group.has_unseen = true;
    group.stories.push({
      id: r.id,
      user_id: r.user_id,
      image_url: r.image_url,
      caption: r.caption,
      created_at: r.created_at,
      expires_at: r.expires_at,
      is_viewed: isViewed,
    });
  }

  const groups = Array.from(groupsMap.values()).sort((a, b) => {
    if (a.user.id === req.user.id) return -1;
    if (b.user.id === req.user.id) return 1;
    if (a.has_unseen !== b.has_unseen) return a.has_unseen ? -1 : 1;
    return 0;
  });

  res.json({ story_groups: groups });
});

router.post('/', auth, imageUpload.single('image'), verifyUploadedImage, (req, res) => {
  const caption = String((req.body && req.body.caption) || '').trim().slice(0, 200);
  if (!req.file) {
    return res.status(400).json({ error: 'An image file (JPEG/PNG/WebP/GIF) is required' });
  }
  const imageUrl = `/uploads/${req.file.filename}`;

  const result = db
    .prepare(
      `INSERT INTO stories (user_id, image_url, caption, expires_at)
       VALUES (?, ?, ?, datetime('now', '+24 hours'))`
    )
    .run(req.user.id, imageUrl, caption);

  const story = db.prepare('SELECT * FROM stories WHERE id = ?').get(result.lastInsertRowid);
  res.status(201).json({ story: { ...story, is_viewed: false } });
});

router.post('/:id/view', auth, (req, res) => {
  const storyId = Number(req.params.id);
  const exists = db.prepare('SELECT id FROM stories WHERE id = ?').get(storyId);
  if (!exists) return res.status(404).json({ error: 'Story not found' });

  db.prepare('INSERT OR IGNORE INTO story_views (story_id, user_id) VALUES (?, ?)').run(
    storyId,
    req.user.id
  );
  res.json({ viewed: true });
});

module.exports = router;
