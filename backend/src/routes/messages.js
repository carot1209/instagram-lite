const express = require('express');
const db = require('../db');
const auth = require('../middleware/auth');
const { imageUpload, verifyUploadedImage } = require('../middleware/upload');
const { sendToUser } = require('../ws');

const router = express.Router();

// List conversations (users with message history + last message + unread count)
router.get('/conversations', auth, (req, res) => {
  const me = req.user.id;
  const rows = db
    .prepare(
      `SELECT
         u.id, u.username, u.full_name, u.avatar_url,
         m.id AS last_message_id,
         m.sender_id AS last_sender_id,
         m.content AS last_message,
         m.image_url AS last_image_url,
         m.created_at AS last_message_at,
         (SELECT COUNT(*) FROM messages um
          WHERE um.sender_id = u.id AND um.receiver_id = ? AND um.is_read = 0) AS unread_count
       FROM users u
       JOIN messages m ON m.id = (
         SELECT id FROM messages
         WHERE (sender_id = ? AND receiver_id = u.id)
            OR (sender_id = u.id AND receiver_id = ?)
         ORDER BY created_at DESC, id DESC
         LIMIT 1
       )
       WHERE u.id != ?
       ORDER BY m.created_at DESC, m.id DESC`
    )
    .all(me, me, me, me);

  const conversations = rows.map((r) => ({
    peer: {
      id: r.id,
      username: r.username,
      full_name: r.full_name,
      avatar_url: r.avatar_url,
    },
    last_message: r.last_message || (r.last_image_url ? '[Hình ảnh]' : ''),
    last_sender_id: r.last_sender_id,
    last_message_at: r.last_message_at,
    unread_count: Number(r.unread_count || 0),
  }));

  res.json({ conversations });
});

// Get message history with a specific user & push read receipt
router.get('/:userId', auth, (req, res) => {
  const me = req.user.id;
  const peerId = Number(req.params.userId);

  const peer = db
    .prepare('SELECT id, username, full_name, avatar_url FROM users WHERE id = ?')
    .get(peerId);
  if (!peer) return res.status(404).json({ error: 'User not found' });

  const updated = db
    .prepare('UPDATE messages SET is_read = 1 WHERE sender_id = ? AND receiver_id = ? AND is_read = 0')
    .run(peerId, me);

  if (updated.changes > 0) {
    sendToUser(peerId, { type: 'messages_read', by_user_id: me });
  }

  const messages = db
    .prepare(
      `SELECT id, sender_id, receiver_id, content, image_url, is_read, created_at
       FROM messages
       WHERE (sender_id = ? AND receiver_id = ?)
          OR (sender_id = ? AND receiver_id = ?)
       ORDER BY created_at ASC, id ASC`
    )
    .all(me, peerId, peerId, me);

  res.json({ peer, messages });
});

// Send a direct message (text and/or image)
router.post('/:userId', auth, imageUpload.single('image'), verifyUploadedImage, (req, res) => {
  const me = req.user.id;
  const peerId = Number(req.params.userId);
  const content = String((req.body && req.body.content) || '').trim().slice(0, 2000);
  const imageUrl = req.file ? `/uploads/${req.file.filename}` : '';

  if (!content && !imageUrl) {
    return res.status(400).json({ error: 'Message text or image is required' });
  }
  if (peerId === me) return res.status(400).json({ error: 'Cannot message yourself' });

  const peer = db
    .prepare('SELECT id, username, full_name, avatar_url FROM users WHERE id = ?')
    .get(peerId);
  if (!peer) return res.status(404).json({ error: 'User not found' });

  const result = db
    .prepare('INSERT INTO messages (sender_id, receiver_id, content, image_url) VALUES (?, ?, ?, ?)')
    .run(me, peerId, content, imageUrl);

  const message = db.prepare('SELECT * FROM messages WHERE id = ?').get(result.lastInsertRowid);

  // Push real-time event over WebSocket
  const event = { type: 'new_message', message };
  sendToUser(peerId, event);
  sendToUser(me, event);

  res.status(201).json({ message });
});

module.exports = router;
