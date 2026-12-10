const assert = require('assert');
const fs = require('fs');
const path = require('path');
const WebSocket = require('ws');
const seed = require('../src/seed');
const { server } = require('../src/server');

async function runTests() {
  seed();

  await new Promise((resolve) => server.listen(0, resolve));
  const { port } = server.address();
  const baseUrl = `http://127.0.0.1:${port}`;
  const wsUrl = `ws://127.0.0.1:${port}/ws`;

  async function req(method, endpoint, { token, body, formData } = {}) {
    const headers = {};
    if (token) headers.Authorization = `Bearer ${token}`;
    if (body) headers['Content-Type'] = 'application/json';
    const res = await fetch(`${baseUrl}${endpoint}`, {
      method,
      headers,
      body: formData || (body ? JSON.stringify(body) : undefined),
    });
    const data = await res.json();
    return { status: res.status, data };
  }

  try {
    // 1. Health check
    const health = await req('GET', '/api/health');
    assert.strictEqual(health.status, 200);
    assert.strictEqual(health.data.status, 'ok');

    // 2. Register & Login
    const unique = Date.now();
    const reg = await req('POST', '/api/auth/register', {
      body: {
        username: `tester_${unique}`,
        email: `tester_${unique}@demo.com`,
        password: 'password123',
        full_name: 'Test User',
      },
    });
    assert.strictEqual(reg.status, 201);
    const token = reg.data.token;

    const login = await req('POST', '/api/auth/login', {
      body: { identifier: 'minh.dev', password: '123456' },
    });
    assert.strictEqual(login.status, 200);
    const minhToken = login.data.token;
    const minhId = login.data.user.id;

    // 3. Feed + Like + Save + Comment
    const feed = await req('GET', '/api/posts', { token });
    assert.strictEqual(feed.status, 200);
    assert.ok(feed.data.posts.length >= 3);
    const firstPostId = feed.data.posts[0].id;

    assert.strictEqual((await req('POST', `/api/posts/${firstPostId}/like`, { token })).data.liked, true);
    assert.strictEqual((await req('POST', `/api/posts/${firstPostId}/save`, { token })).data.saved, true);
    assert.strictEqual(
      (await req('POST', `/api/posts/${firstPostId}/comments`, { token, body: { content: 'Nice!' } })).status,
      201
    );

    // 4. Security check: reject spoofed image (text bytes pretending to be image/png)
    const fakeForm = new FormData();
    fakeForm.append('caption', 'Spoofed');
    fakeForm.append('image', new Blob([Buffer.from('<svg><script>alert(1)</script></svg>')], { type: 'image/png' }), 'evil.png');
    const spoofRes = await req('POST', '/api/posts', { token, formData: fakeForm });
    assert.strictEqual(spoofRes.status, 400);

    // 5. Valid PNG upload for Post & Story
    const samplePngPath = path.join(__dirname, '..', 'uploads', 'sample-post-1.png');
    const pngBytes = fs.readFileSync(samplePngPath);

    const postForm = new FormData();
    postForm.append('caption', 'Real PNG upload');
    postForm.append('image', new Blob([pngBytes], { type: 'image/png' }), 'post.png');
    const createdPost = await req('POST', '/api/posts', { token, formData: postForm });
    assert.strictEqual(createdPost.status, 201);

    const storyForm = new FormData();
    storyForm.append('caption', '24h Story');
    storyForm.append('image', new Blob([pngBytes], { type: 'image/png' }), 'story.png');
    assert.strictEqual((await req('POST', '/api/stories', { token, formData: storyForm })).status, 201);

    // 6. Reels: list, like, comment, and valid MP4 magic-byte upload
    const reelsRes = await req('GET', '/api/reels', { token });
    assert.strictEqual(reelsRes.status, 200);
    assert.ok(reelsRes.data.reels.length >= 3);
    const reelId = reelsRes.data.reels[0].id;

    assert.strictEqual((await req('POST', `/api/reels/${reelId}/like`, { token })).data.liked, true);
    assert.strictEqual(
      (await req('POST', `/api/reels/${reelId}/comments`, { token, body: { content: 'Reel hay qua!' } })).status,
      201
    );

    // Minimal valid MP4 ftyp header bytes
    const mp4Stub = Buffer.from([0x00, 0x00, 0x00, 0x18, 0x66, 0x74, 0x79, 0x70, 0x6d, 0x70, 0x34, 0x32]);
    const reelForm = new FormData();
    reelForm.append('caption', 'Uploaded MP4 reel');
    reelForm.append('video', new Blob([mp4Stub], { type: 'video/mp4' }), 'clip.mp4');
    assert.strictEqual((await req('POST', '/api/reels', { token, formData: reelForm })).status, 201);

    // 7. Rich DM (text + image) + Secure WebSocket auth handshake + typing event
    const wsResult = new Promise((resolve, reject) => {
      const ws = new WebSocket(wsUrl);
      let gotTyping = false;
      const timer = setTimeout(() => {
        ws.close();
        reject(new Error('WebSocket test timeout'));
      }, 4000);

      ws.on('open', () => {
        ws.send(JSON.stringify({ type: 'auth', token: minhToken }));
      });

      ws.on('message', async (raw) => {
        const evt = JSON.parse(raw.toString());
        if (evt.type === 'connected') {
          // Send a DM with an attached image
          const dmForm = new FormData();
          dmForm.append('content', 'Check out this photo!');
          dmForm.append('image', new Blob([pngBytes], { type: 'image/png' }), 'dm.png');
          const dmRes = await req('POST', `/api/messages/${minhId}`, { token, formData: dmForm });
          assert.strictEqual(dmRes.status, 201);
          assert.ok(dmRes.data.message.image_url.startsWith('/uploads/'));
        } else if (evt.type === 'typing') {
          gotTyping = true;
        } else if (evt.type === 'new_message') {
          clearTimeout(timer);
          ws.close();
          resolve({ message: evt.message, gotTyping });
        }
      });
    });

    const { message } = await wsResult;
    assert.strictEqual(message.content, 'Check out this photo!');
    assert.ok(message.image_url.startsWith('/uploads/'));

    console.log('ALL TESTS PASSED (Auth, Security Magic-Bytes, Feed, Stories, Reels, Rich DM + Secure WS)');
  } finally {
    server.close();
  }
}

runTests().catch((err) => {
  console.error('TEST FAILED:', err);
  process.exit(1);
});
