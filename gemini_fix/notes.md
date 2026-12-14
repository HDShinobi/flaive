# Nhật ký sửa đổi (Gemini Fix)

Tài liệu này ghi lại chi tiết các lỗi đã được sửa đổi và cập nhật trong dự án `LosslessMusic-v2`.

---

## 1. Sửa lỗi file tải về thiếu Metadata (Go Backend)

### Vấn đề
Khi bài hát được tải về thông qua các JS extensions, ứng dụng chỉ nhúng `Genre` và `Label` (nếu có) thông qua hàm `EmbedGenreLabel` của Go backend (chỉ áp dụng cho định dạng `.flac`), bỏ qua toàn bộ thông tin quan quan trọng khác như Tên bài hát, Ca sĩ, Album, Ảnh bìa (Cover Art), Số thứ tự bài, Năm phát hành, v.v.

### Cách khắc phục
- **File chỉnh sửa**: [go_backend/extension_providers.go](file:///Users/dinhvanhoang/Projects/LosslessMusic-v2/go_backend/extension_providers.go)
- **Giải pháp**:
  1. Thêm hàm helper `embedMetadataAfterDownload(req DownloadRequest, filePath string)` vào cuối file `extension_providers.go`.
  2. Hàm này kiểm tra xem file tải về có phải là FLAC hay không (qua `canEmbedGenreLabel`).
  3. Nếu có, tiến hành tải ảnh bìa (Cover Art) từ URL `req.CoverURL` vào memory bằng hàm `downloadCoverToMemory` (có hỗ trợ nâng cấp chất lượng ảnh tối đa qua cấu hình `req.EmbedMaxQualityCover`).
  4. Tạo cấu trúc metadata đầy đủ bao gồm các trường: Title, Artist, Album, AlbumArtist, ArtistTagMode, Date, TrackNumber, TotalTracks, DiscNumber, TotalDiscs, ISRC, Genre, Label, Copyright, Composer.
  5. Gọi hàm `EmbedMetadataWithCoverData` nếu có ảnh bìa hoặc `EmbedMetadata` nếu không có để nhúng trực tiếp vào file nhạc FLAC.
  6. Thay thế hai cuộc gọi cũ đến `EmbedGenreLabel` (tại dòng 2420 trong luồng tải chính và dòng 2588 trong luồng fallback) bằng hàm helper `embedMetadataAfterDownload`.

---

## 2. Thêm hiển thị Phần trăm & cập nhật Status Bar ở tab hàng đợi

### Vấn đề
1. Khi tải nhạc bằng JS extension, tiến trình được báo cáo dưới dạng phần trăm (tỷ lệ 0.0 - 1.0) nhưng số byte tải về và tổng số byte luôn bằng 0 (`bytesReceived = 0`, `bytesTotal = 0`).
2. Trong hàm `SetItemProgress` của Go backend (`progress.go`), nếu số byte nhận được bằng 0 và status hiện tại là `preparing`, hàm này sẽ bỏ qua việc cập nhật `Progress` (đặt về 0) và không chuyển status sang `downloading`. Điều này làm cho UI luôn nhận diện bài hát ở trạng thái chuẩn bị (`preparing`) với tiến trình `0`, khiến status bar bị ẩn hoặc hiển thị indeterminate chạy liên tục.
3. Hàm định dạng text trạng thái tải ở phía Dart (`formatProgressLine`) chỉ tính toán phần trăm khi có tổng số byte (`totalBytes > 0`). Khi tải qua extension, `totalBytes = 0` nên dòng trạng thái chỉ hiện `0.0 MB` (hoặc dung lượng đã tải) mà không có phần trăm tiến trình.

### Cách khắc phục
- **File chỉnh sửa**:
  1. [go_backend/extension_providers.go](file:///Users/dinhvanhoang/Projects/LosslessMusic-v2/go_backend/extension_providers.go):
     - Gọi `SetItemDownloading(req.ItemID)` ngay khi bắt đầu gọi JS extension để tải nhạc (trong cả luồng tải chính và luồng fallback). Việc này chuyển trạng thái của tiến trình sang `downloading` ngay lập tức, cho phép Go backend lưu tiến trình thực tế do extension báo cáo và không bị reset về 0.
  2. [lib/util/format_progress.dart](file:///Users/dinhvanhoang/Projects/LosslessMusic-v2/lib/util/format_progress.dart):
     - Cập nhật hàm `formatProgressLine` nhận thêm tham số `progress`.
     - Nếu `totalBytes` null hoặc bằng 0 nhưng có `progress >= 0`, hàm sẽ định dạng và hiển thị phần trăm tiến trình (ví dụ: `45%`, `0%`).
  3. [lib/widgets/queue_item.dart](file:///Users/dinhvanhoang/Projects/LosslessMusic-v2/lib/widgets/queue_item.dart):
     - Truyền thêm `progress: item.progress` từ widget `QueueItem` vào hàm format `formatProgressLine` khi ở trạng thái `downloading`.
     - Thay đổi điều kiện lấy giá trị của LinearProgressIndicator (`stripValue`) từ `item.progress > 0` thành `item.progress >= 0`. Điều này giúp status bar hiển thị dưới dạng determinate ngay từ khi bắt đầu tải (0%) thay vì hiển thị indeterminate.

