# Đánh giá Spec — Native Background Download Worker

Tài liệu này ghi lại các phát hiện, lỗi kiến trúc tiềm ẩn và giải pháp tối ưu hóa cho bản thiết kế hệ thống tải nhạc chạy nền (Kotlin Foreground Service) tại [2026-07-01-native-background-download-worker-design.md](file:///Users/dinhvanhoang/Projects/LosslessMusic-v2/docs/superpowers/specs/2026-07-01-native-background-download-worker-design.md).

---

## 1. Khởi tạo Go Backend trong Background Service (Lỗi Kiến trúc Nghiêm trọng)

*   **Vấn đề:** Khi app bị swipe away (hoặc hệ điều hành kill process), Android có thể tái khởi động Service từ một process sạch hoàn toàn để tiếp tục công việc tải nhạc. Khi đó, Go backend (phần extension engine) chưa hề được khởi tạo do Flutter Engine (nơi gọi `initExtensionSystem` và `loadExtensionsFromDir`) không chạy. Gọi `Bridge.downloadByStrategy` lúc này sẽ gây crash hoặc lỗi không tìm thấy extension.
*   **Giải pháp:** Trong hàm `onCreate` hoặc đầu `onStartCommand` của Kotlin Service, bắt buộc phải tự thực hiện khởi tạo lại Go backend:
    ```kotlin
    val extDir = File(applicationContext.filesDir, "extensions").absolutePath
    val dataDir = File(applicationContext.filesDir, "ext_data").absolutePath
    
    // Khởi tạo các thư mục lưu trữ và cấu hình cho engine Go
    Bridge.initExtensionSystem(extDir, dataDir)
    Bridge.loadExtensionsFromDir(extDir)
    
    // Đảm bảo set app version để có User-Agent đúng chuẩn khi tải qua API
    val versionName = try {
        packageManager.getPackageInfo(packageName, 0).versionName ?: ""
    } catch (_: Exception) { "" }
    Bridge.setAppVersion(versionName)
    ```

---

## 2. Hủy luồng Blocking JNI khi dừng Service

*   **Vấn đề:** Các lệnh gọi từ Kotlin vào Go (như `Bridge.downloadByStrategy(...)`) là các lệnh gọi đồng bộ (blocking JNI). Khi Service dừng (ví dụ: nhận `ACTION_STOP` hoặc `onDestroy`), việc hủy Coroutine Job của Kotlin sẽ **không** ngắt được tác vụ tải đang chạy bên phía Go.
*   **Giải pháp:** Kotlin Service cần theo dõi `currentItemId` đang chạy. Khi dừng hoặc huỷ Service, phải gọi trực tiếp hàm native `Bridge.cancelDownload(currentItemId)` để Go chủ động huỷ kết nối mạng và đóng luồng ghi file trước khi Service shutdown.

---

## 3. Tối ưu hóa Disk I/O cho cơ chế Poll Snapshot

*   **Vấn đề:** Dart thực hiện poll snapshot tiến độ mỗi 500ms. Việc liên tục đọc file JSON từ bộ nhớ flash (`filesDir`) trên Main Thread của `MainActivity` có thể gây lag nhẹ (micro-stutters) cho UI.
*   **Giải pháp:** 
    *   **In-Memory Cache:** Lưu bản snapshot JSON mới nhất dưới dạng một biến `volatile String` (hoặc `AtomicReference`) ngay trên `companion object` của Service. Khi Dart gọi `getNativeDownloadWorkerSnapshot()`, MethodChannel sẽ trả về chuỗi này trực tiếp từ RAM của process chung mà không cần đọc disk.
    *   **Fallback:** Chỉ đọc file trên Disk khi Service không còn hoạt động (ví dụ: app khởi động lại sau khi tải xong).
    *   **Atomic Write:** Khi ghi snapshot từ Kotlin Service xuống file, ghi ra một file tạm (ví dụ: `snapshot.json.tmp`) rồi rename sang `snapshot.json` để tránh tình trạng Dart đọc đúng lúc file đang ghi dở dẫn đến lỗi parse JSON.

---

## 4. An toàn cú pháp khi gọi FFmpegKit

*   **Vấn đề:** Bản thiết kế đề xuất gọi lệnh qua `FFmpegKit.execute(commandString)`. Tuy nhiên, lệnh dạng chuỗi đơn sẽ bị chia tách theo khoảng trắng. Nếu tên bài hát, nghệ sĩ hoặc album chứa dấu cách hoặc ký tự đặc biệt như dấu nháy, lệnh FFmpeg sẽ bị lỗi cú pháp và không nhúng được metadata.
*   **Giải pháp:** Sử dụng hàm `FFmpegKit.executeWithArguments(argsArray)` nhận một mảng các tham số đã được tách sẵn (giống như cách lớp `FfmpegMetadataService` ở Dart đang làm) để đảm bảo an toàn tuyệt đối cho mọi dữ liệu metadata đầu vào.

---

## 5. Đính chính thông tin ProGuard/R8 & Package Name

*   **R8 Keep-rules:** Trong file Gradle hiện tại, tính năng tối ưu mã nguồn đang bị tắt hoàn toàn (`isMinifyEnabled = false`, `isShrinkResources = false`). Do đó, hiện tại không có rules proguard nào đang hoạt động. Nếu kích hoạt minify trong tương lai, cần bổ sung cấu hình giữ lại (`-keep`) các class native của cả Go Backend và FFmpegKit.
*   **Package Name của FFmpegKit:** Package chứa các class native Java của thư viện FFmpegKit là `com.ffmpegkit.*` (ví dụ: `com.ffmpegkit.FFmpegKit`, `com.ffmpegkit.ReturnCode`), không phải package của plugin wrapper Flutter `com.antonkarpenko.ffmpegkit.*`. Kotlin code cần import đúng package native.

---

## 6. Khả năng tương thích Android 15+

*   **Vấn đề:** Ghi đè `onTimeout` để xử lý giới hạn 6 giờ của `dataSync` foreground service là tính năng mới từ API 35 (Android 15).
*   **Giải pháp:** Bổ sung annotation `@RequiresApi(Build.VERSION_CODES.VANILLA_ICE_CREAM)` hoặc `@RequiresApi(35)` ở phía Kotlin để tránh lỗi kiểm tra API trên các phiên bản Android cũ hơn.
