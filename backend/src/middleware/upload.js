const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const multer = require('multer');
const { UPLOAD_DIR } = require('../config');

fs.mkdirSync(UPLOAD_DIR, { recursive: true });

// Magic-byte signatures to prevent spoofed mimetypes / SVG XSS
function isValidImageFile(filePath) {
  const fd = fs.openSync(filePath, 'r');
  try {
    const buf = Buffer.alloc(12);
    const bytesRead = fs.readSync(fd, buf, 0, 12, 0);
    if (bytesRead < 4) return false;
    // JPEG: FF D8 FF
    if (buf[0] === 0xff && buf[1] === 0xd8 && buf[2] === 0xff) return true;
    // PNG: 89 50 4E 47 0D 0A 1A 0A
    if (buf[0] === 0x89 && buf[1] === 0x50 && buf[2] === 0x4e && buf[3] === 0x47) return true;
    // GIF: 47 49 46 38
    if (buf[0] === 0x47 && buf[1] === 0x49 && buf[2] === 0x46 && buf[3] === 0x38) return true;
    // WebP: RIFF....WEBP
    if (
      bytesRead >= 12 &&
      buf.toString('ascii', 0, 4) === 'RIFF' &&
      buf.toString('ascii', 8, 12) === 'WEBP'
    ) {
      return true;
    }
    return false;
  } finally {
    fs.closeSync(fd);
  }
}

function isValidVideoFile(filePath) {
  const fd = fs.openSync(filePath, 'r');
  try {
    const buf = Buffer.alloc(12);
    const bytesRead = fs.readSync(fd, buf, 0, 12, 0);
    if (bytesRead < 8) return false;
    // MP4 / QuickTime: ....ftyp
    if (buf.toString('ascii', 4, 8) === 'ftyp') return true;
    // WebM / Matroska: 1A 45 DF A3
    if (buf[0] === 0x1a && buf[1] === 0x45 && buf[2] === 0xdf && buf[3] === 0xa3) return true;
    return false;
  } finally {
    fs.closeSync(fd);
  }
}

function makeStorage(allowedExts, fallbackExt) {
  return multer.diskStorage({
    destination: (_req, _file, cb) => cb(null, UPLOAD_DIR),
    filename: (_req, file, cb) => {
      const ext = path.extname(file.originalname || '').toLowerCase();
      const safeExt = allowedExts.includes(ext) ? ext : fallbackExt;
      const name = `${Date.now()}-${crypto.randomBytes(6).toString('hex')}${safeExt}`;
      cb(null, name);
    },
  });
}

const IMAGE_EXTS = ['.jpg', '.jpeg', '.png', '.webp', '.gif'];
const VIDEO_EXTS = ['.mp4', '.webm', '.mov'];

const imageUpload = multer({
  storage: makeStorage(IMAGE_EXTS, '.jpg'),
  limits: { fileSize: 10 * 1024 * 1024 }, // 10MB
  fileFilter: (_req, file, cb) => {
    const allowedMime = ['image/jpeg', 'image/png', 'image/webp', 'image/gif'];
    if (file.mimetype && allowedMime.includes(file.mimetype)) {
      return cb(null, true);
    }
    cb(new Error('Only JPEG, PNG, WebP, or GIF images are allowed'));
  },
});

const videoUpload = multer({
  storage: makeStorage(VIDEO_EXTS, '.mp4'),
  limits: { fileSize: 30 * 1024 * 1024 }, // 30MB max for Lite Reels
  fileFilter: (_req, file, cb) => {
    const allowedMime = ['video/mp4', 'video/webm', 'video/quicktime'];
    if (file.mimetype && allowedMime.includes(file.mimetype)) {
      return cb(null, true);
    }
    cb(new Error('Only MP4, WebM, or MOV videos are allowed'));
  },
});

function verifyUploadedImage(req, res, next) {
  if (!req.file) return next();
  if (!isValidImageFile(req.file.path)) {
    fs.unlink(req.file.path, () => {});
    return res.status(400).json({ error: 'Invalid or corrupted image file signature' });
  }
  next();
}

function verifyUploadedVideo(req, res, next) {
  if (!req.file) return next();
  if (!isValidVideoFile(req.file.path)) {
    fs.unlink(req.file.path, () => {});
    return res.status(400).json({ error: 'Invalid or corrupted video file signature' });
  }
  next();
}

module.exports = {
  imageUpload,
  videoUpload,
  verifyUploadedImage,
  verifyUploadedVideo,
};
