const express = require('express');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const db = require('../db');
const { JWT_SECRET, JWT_EXPIRES_IN } = require('../config');
const auth = require('../middleware/auth');

const router = express.Router();

function signToken(userId) {
  return jwt.sign({ userId }, JWT_SECRET, { expiresIn: JWT_EXPIRES_IN });
}

router.post('/register', (req, res) => {
  const { username, email, password, full_name = '' } = req.body || {};

  if (!username || !email || !password) {
    return res.status(400).json({ error: 'username, email, and password are required' });
  }

  const cleanUsername = String(username).trim().toLowerCase().replace(/[^a-z0-9._]/g, '');
  const cleanEmail = String(email).trim().toLowerCase();

  if (cleanUsername.length < 3) {
    return res.status(400).json({ error: 'Username must be at least 3 valid characters' });
  }
  if (String(password).length < 6) {
    return res.status(400).json({ error: 'Password must be at least 6 characters' });
  }

  const existing = db
    .prepare('SELECT id FROM users WHERE username = ? OR email = ?')
    .get(cleanUsername, cleanEmail);
  if (existing) {
    return res.status(409).json({ error: 'Username or email already exists' });
  }

  const passwordHash = bcrypt.hashSync(String(password), 10);
  const avatarUrl = `/uploads/avatar-default.png`;

  const result = db
    .prepare(
      'INSERT INTO users (username, email, password_hash, full_name, avatar_url) VALUES (?, ?, ?, ?, ?)'
    )
    .run(cleanUsername, cleanEmail, passwordHash, String(full_name).trim() || cleanUsername, avatarUrl);

  const user = db
    .prepare('SELECT id, username, email, full_name, bio, avatar_url, created_at FROM users WHERE id = ?')
    .get(result.lastInsertRowid);

  res.status(201).json({ token: signToken(user.id), user });
});

router.post('/login', (req, res) => {
  const { identifier, password } = req.body || {};
  if (!identifier || !password) {
    return res.status(400).json({ error: 'identifier (username/email) and password are required' });
  }

  const lookup = String(identifier).trim().toLowerCase();
  const row = db
    .prepare('SELECT * FROM users WHERE username = ? OR email = ?')
    .get(lookup, lookup);

  if (!row || !bcrypt.compareSync(String(password), row.password_hash)) {
    return res.status(401).json({ error: 'Invalid username/email or password' });
  }

  const { password_hash: _removed, ...user } = row;
  res.json({ token: signToken(user.id), user });
});

router.get('/me', auth, (req, res) => {
  res.json({ user: req.user });
});

module.exports = router;
