# Instagram Lite (Flutter + Node.js Full-Stack)

Ứng dụng **Instagram Lite** gọn nhẹ, tập trung tối đa vào trải nghiệm cốt lõi: **Lướt Feed**, **Reels**, và **Nhắn tin trực tiếp (DM)**, kèm các lớp bảo mật thực tế.

## Tính năng trọng tâm

1. **Lướt Feed & Stories 24h** — Bảng tin mượt, double-tap thả tim, bình luận bottom sheet, lưu bài viết, thanh Story 24h có vòng gradient, nút đăng bài nhanh ngay trên Feed.
2. **Reels Lite** — Vuốt dọc toàn màn hình (`PageView`), phát video MP4/WebM nhẹ (`video_player`), chạm để tạm dừng/bật tắt tiếng, double-tap thả tim, bình luận trực tiếp & tải Reel mới lên server.
3. **Nhắn tin trực tiếp (DM Real-time)** — Danh sách hội thoại có số tin chưa đọc, nhắn tin tức thì qua WebSocket, **gửi ảnh trong DM**, hiển thị **"Đang nhập..." (Typing)** và **"Đã xem" (Seen)** theo thời gian thực.
4. **Bảo mật nâng cấp** — `helmet` security headers, `express-rate-limit` chống brute-force/spam, kiểm tra **magic bytes** file ảnh/video (chặn giả mạo mimetype & SVG XSS), xác thực WebSocket qua handshake đầu tiên (không lộ JWT trên URL), lưu token bằng `flutter_secure_storage`.

## 1. Chạy Backend API

Yêu cầu: **Node.js 22.5+** (sử dụng SQLite tích hợp `node:sqlite`).

```powershell
cd backend
npm install
npm run seed    # Tạo dữ liệu mẫu (Users, Feed, Stories, Reels, DM)
npm run test    # Chạy bộ test tự động toàn bộ API, bảo mật & WebSocket
npm start       # Khởi chạy tại http://localhost:3000
```

**Tài khoản demo (mật khẩu `123456`):** `minh.dev`, `linh.photo`, `khoa.travel`

## 2. Chạy ứng dụng Flutter (`mobile/`)

```powershell
cd mobile
flutter create .
flutter pub get
flutter run
```

> - Android Emulator tự kết nối `http://10.0.2.2:3000`; iOS/Web/Desktop dùng `http://localhost:3000`.
> - Chạy trên điện thoại thật cùng Wi-Fi: `flutter run --dart-define=API_BASE_URL=http://192.168.x.x:3000`

## Danh sách API chính

- **Auth**: `POST /api/auth/register` | `POST /api/auth/login` | `GET /api/auth/me`
- **Feed**: `GET /api/posts` | `POST /api/posts` | `GET /api/posts/saved` | `POST /api/posts/:id/like` | `POST /api/posts/:id/save` | `GET/POST /api/posts/:id/comments`
- **Stories 24h**: `GET /api/stories` | `POST /api/stories` | `POST /api/stories/:id/view`
- **Reels**: `GET /api/reels` | `POST /api/reels` | `POST /api/reels/:id/like` | `GET/POST /api/reels/:id/comments`
- **DM & WebSocket**: `GET /api/messages/conversations` | `GET /api/messages/:userId` | `POST /api/messages/:userId` (text + ảnh) | `WS /ws` (auth handshake, `new_message`, `typing`, `messages_read`)
