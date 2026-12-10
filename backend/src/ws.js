const { WebSocketServer } = require('ws');
const jwt = require('jsonwebtoken');
const { JWT_SECRET } = require('./config');

// Map<userId, Set<WebSocket>>
const clients = new Map();

function registerClient(userId, ws) {
  if (!clients.has(userId)) {
    clients.set(userId, new Set());
  }
  clients.get(userId).add(ws);
}

function unregisterClient(userId, ws) {
  const set = clients.get(userId);
  if (!set) return;
  set.delete(ws);
  if (set.size === 0) clients.delete(userId);
}

function sendToUser(userId, event) {
  const set = clients.get(Number(userId));
  if (!set) return;
  const data = JSON.stringify(event);
  for (const ws of set) {
    if (ws.readyState === 1) {
      ws.send(data);
    }
  }
}

function initWebSocket(server) {
  const wss = new WebSocketServer({ server, path: '/ws' });

  wss.on('connection', (ws) => {
    let authedUserId = null;

    // Require first-message auth handshake within 5 seconds (avoids leaking JWT in URL logs)
    const authTimeout = setTimeout(() => {
      if (authedUserId === null) {
        ws.close(4001, 'Authentication timeout');
      }
    }, 5000);

    ws.on('message', (raw) => {
      let msg;
      try {
        msg = JSON.parse(raw.toString());
      } catch (_) {
        return;
      }

      if (authedUserId === null) {
        if (msg.type !== 'auth' || !msg.token) {
          ws.close(4001, 'Auth message required');
          return;
        }
        try {
          const payload = jwt.verify(String(msg.token), JWT_SECRET);
          authedUserId = Number(payload.userId);
          clearTimeout(authTimeout);
          registerClient(authedUserId, ws);
          ws.send(JSON.stringify({ type: 'connected', userId: authedUserId }));
        } catch (_) {
          ws.close(4002, 'Invalid token');
        }
        return;
      }

      // Authenticated real-time DM events: typing indicator & read receipt
      if (msg.type === 'typing' && msg.to_user_id) {
        sendToUser(Number(msg.to_user_id), {
          type: 'typing',
          from_user_id: authedUserId,
          is_typing: Boolean(msg.is_typing),
        });
      }
    });

    ws.on('close', () => {
      clearTimeout(authTimeout);
      if (authedUserId !== null) {
        unregisterClient(authedUserId, ws);
      }
    });
  });

  return wss;
}

module.exports = { initWebSocket, sendToUser };
