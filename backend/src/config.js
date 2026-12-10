const path = require('path');

const ROOT_DIR = path.resolve(__dirname, '..');

module.exports = {
  PORT: Number(process.env.PORT) || 3000,
  JWT_SECRET: process.env.JWT_SECRET || 'instagram_lite_dev_secret_change_in_production',
  JWT_EXPIRES_IN: '7d',
  DB_PATH: process.env.DB_PATH
    ? path.resolve(ROOT_DIR, process.env.DB_PATH)
    : path.join(ROOT_DIR, 'data', 'instagram_lite.db'),
  UPLOAD_DIR: path.join(ROOT_DIR, 'uploads'),
  STORY_TTL_HOURS: 24,
};
