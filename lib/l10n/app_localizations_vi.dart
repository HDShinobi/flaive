// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class AppLocalizationsVi extends AppLocalizations {
  AppLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String get appTitle => 'Flaive';

  @override
  String get tabSearch => 'Tìm';

  @override
  String get tabQueue => 'Hàng đợi';

  @override
  String get tabServer => 'Máy chủ';

  @override
  String get tabLibrary => 'Thư viện';

  @override
  String get tabSettings => 'Cài đặt';

  @override
  String get sourcesTitle => 'Nguồn & Extension';

  @override
  String get tabInstalled => 'Đã cài';

  @override
  String get tabDiscover => 'Khám phá';

  @override
  String get tabPriority => 'Ưu tiên';

  @override
  String get noExtensions => 'Chưa có nguồn nào. Thêm ở Khám phá.';

  @override
  String get comingSoon => 'Sắp có';

  @override
  String get permissions => 'Quyền truy cập';

  @override
  String get permNetwork => 'Mạng';

  @override
  String get permStorage => 'Lưu trữ cục bộ';

  @override
  String get permFile => 'Ghi file';

  @override
  String get removeExtension => 'Gỡ extension';

  @override
  String get settings => 'Cài đặt';

  @override
  String sourcesInUse(int count) {
    return 'đang dùng $count nguồn';
  }

  @override
  String get enabled => 'Bật';

  @override
  String get disabled => 'Tắt';

  @override
  String get extNotFound => 'Không tìm thấy extension';

  @override
  String get permNone => 'Không yêu cầu quyền đặc biệt';

  @override
  String get aggregatorSource => 'Nguồn tổng hợp';

  @override
  String get changeAggregator => 'Đổi';

  @override
  String get install => 'Cài';

  @override
  String get installed => 'Đã cài';

  @override
  String get installing => 'Đang cài...';

  @override
  String get allCategories => 'Tất cả';

  @override
  String get catDownload => 'Tải';

  @override
  String get catMetadata => 'Metadata';

  @override
  String get catLyrics => 'Lyrics';

  @override
  String get discoverEmpty => 'Chưa có extension nào. Kiểm tra nguồn tổng hợp.';

  @override
  String get discoverError => 'Không tải được danh sách. Kiểm tra nguồn/URL.';

  @override
  String get changeAggregatorTitle => 'Đổi nguồn tổng hợp';

  @override
  String get aggregatorUrlHint => 'Dán URL repos.json';

  @override
  String get save => 'Lưu';

  @override
  String get cancel => 'Huỷ';

  @override
  String get installFailed => 'Cài thất bại';

  @override
  String get invalidUrl => 'URL không hợp lệ';

  @override
  String get priorityIntro => 'Best-source thử lần lượt theo thứ tự này.';

  @override
  String get groupDownload => 'Tải';

  @override
  String get groupMetadata => 'Metadata';

  @override
  String get priorityEmpty => 'Chưa có nguồn nào cho mục này.';

  @override
  String get searchHint => 'Tìm bài hát, album...';

  @override
  String get searchEmpty => 'Không có kết quả.';

  @override
  String get searchNoSources => 'Chưa có nguồn nào. Vào Khám phá để cài.';

  @override
  String get searchError => 'Tìm kiếm lỗi.';

  @override
  String get download => 'Tải';

  @override
  String get downloadStarted => 'Đã thêm vào hàng đợi';

  @override
  String get downloadFailed => 'Tải thất bại';

  @override
  String get queueViewQueue => 'Xem Queue';

  @override
  String get queueEmpty => 'Chưa có tải nào.';

  @override
  String get libraryEmpty => 'Chưa tải bài nào.';

  @override
  String libraryCount(int count) {
    return '$count file';
  }

  @override
  String get refresh => 'Làm mới';

  @override
  String get libraryError => 'Không tải được thư viện.';

  @override
  String get unitMb => 'MB';

  @override
  String get queueError => 'Lỗi tải hàng đợi.';

  @override
  String get settingAskBeforeDownload => 'Chọn nguồn trước khi tải';

  @override
  String get settingAskBeforeDownloadDesc =>
      'Hiển thị bảng chọn nguồn và chất lượng cho mỗi lần tải';

  @override
  String get downloadSheetSource => 'Nguồn';

  @override
  String get downloadSheetQuality => 'Chất lượng';

  @override
  String get downloadCta => 'Tải xuống';

  @override
  String get downloadSheetNoSources =>
      'Chưa có nguồn tải. Cài extension tải trong Khám phá.';

  @override
  String get queueStatusQueued => 'Trong hàng đợi';

  @override
  String get queueStatusFailed => 'Lỗi · chạm để thử lại';

  @override
  String get queueStatusCancelled => 'Đã huỷ · chạm để tải lại';

  @override
  String get queueDownloadAnyway => 'Tải lại';

  @override
  String get queueAlreadyInLibrary => 'Đã có trong thư viện';

  @override
  String get queueStatusDone => 'Verified · đã vào Thư viện';

  @override
  String get queueStatusFinalizing => 'Đang ghi metadata...';

  @override
  String get libraryAll => 'Tất cả';

  @override
  String get libraryAlbums => 'Album';

  @override
  String get librarySingles => 'Single';

  @override
  String get serveBannerTitle => 'Phát qua DLNA';

  @override
  String serveBannerSubtitle(int count) {
    return '$count bài cho thiết bị khác';
  }

  @override
  String discLabel(int number) {
    return 'Đĩa $number';
  }

  @override
  String albumTrackCount(int count) {
    return '$count bài';
  }

  @override
  String get verifiedLossless => 'Lossless thật';

  @override
  String get verifiedUnknown => 'Chưa xác minh';

  @override
  String get verifiedSpectrumNote => 'Phổ minh hoạ. Phân tích đầy đủ sắp có.';

  @override
  String get verdictLossless => 'Lossless — có vẻ thật';

  @override
  String get verdictSuspect => 'Nghi lossy (cutoff phổ thấp)';

  @override
  String get verdictLossy => 'Định dạng lossy';

  @override
  String get verdictInconclusive => 'Chưa đủ dữ liệu';

  @override
  String get verdictHeuristicNote =>
      'Đánh giá dựa trên phổ tần — chỉ mang tính tham khảo.';

  @override
  String get settingCheckUpdate => 'Kiểm tra cập nhật';

  @override
  String get updateAvailableTitle => 'Có bản cập nhật';

  @override
  String updateNewVersionLabel(String version) {
    return 'Phiên bản $version';
  }

  @override
  String get updateDownloadInstall => 'Tải & cài đặt';

  @override
  String get updateLater => 'Để sau';

  @override
  String get updateDownloading => 'Đang tải…';

  @override
  String get updateChecking => 'Đang kiểm tra cập nhật…';

  @override
  String get updateUpToDate => 'Bạn đang dùng bản mới nhất';

  @override
  String get updateFailed => 'Cập nhật thất bại. Vui lòng thử lại sau.';

  @override
  String get filterAll => 'Tất cả';

  @override
  String get filterSong => 'Bài hát';

  @override
  String get filterArtist => 'Nghệ sĩ';

  @override
  String get filterAlbum => 'Album';

  @override
  String get openingArtist => 'Đang mở trang nghệ sĩ…';

  @override
  String get openingAlbum => 'Đang mở trang album…';

  @override
  String get entityNotFound => 'Không tìm thấy thông tin để mở';

  @override
  String get manageEdit => 'Sửa thông tin';

  @override
  String get manageReEnrich => 'Làm mới metadata';

  @override
  String get manageReplayGain => 'Quét ReplayGain';

  @override
  String get manageConvert => 'Đổi định dạng';

  @override
  String get manageDelete => 'Xoá khỏi máy';

  @override
  String get replayGainStarted => 'Đang quét độ to…';

  @override
  String get replayGainDone => 'Đã ghi thẻ ReplayGain';

  @override
  String get replayGainFailed => 'Quét ReplayGain thất bại';

  @override
  String get convertSheetTitle => 'Đổi định dạng';

  @override
  String get convertBitrateLabel => 'Bitrate';

  @override
  String get convertStarted => 'Đang chuyển đổi…';

  @override
  String get convertDone => 'Đã chuyển đổi';

  @override
  String get convertFailed => 'Chuyển đổi thất bại';

  @override
  String get commonConvert => 'Chuyển đổi';

  @override
  String get editSheetTitle => 'Sửa thông tin';

  @override
  String get editFieldTitle => 'Tên bài';

  @override
  String get editFieldArtist => 'Nghệ sĩ';

  @override
  String get editFieldAlbum => 'Album';

  @override
  String get editFieldAlbumArtist => 'Nghệ sĩ album';

  @override
  String get editFieldYear => 'Năm';

  @override
  String get editFieldGenre => 'Thể loại';

  @override
  String get editFieldTrack => 'Số track';

  @override
  String get commonSave => 'Lưu';

  @override
  String get editSaved => 'Đã lưu thông tin';

  @override
  String get editFailed => 'Không lưu được thông tin';

  @override
  String get deleteConfirmTitle => 'Xoá bài này?';

  @override
  String get deleteConfirmBody => 'Tệp sẽ bị xoá vĩnh viễn khỏi thiết bị này.';

  @override
  String get commonDelete => 'Xoá';

  @override
  String get deleteDone => 'Đã xoá bài';

  @override
  String get reEnrichStarted => 'Đang làm mới metadata…';

  @override
  String get reEnrichDone => 'Đã làm mới metadata';

  @override
  String get reEnrichFailed => 'Làm mới thất bại';

  @override
  String get statFormat => 'Định dạng';

  @override
  String get statSize => 'Dung lượng';

  @override
  String get statBitDepth => 'Độ sâu bit';

  @override
  String get statSampleRate => 'Tần số lấy mẫu';

  @override
  String get statBitrate => 'Bitrate';

  @override
  String get verifiedServeTitle => 'Phát cho thiết bị khác';

  @override
  String get serverRunning => 'Đang phát';

  @override
  String get serverStopped => 'Đã tắt';

  @override
  String get serverStart => 'Bật máy chủ';

  @override
  String get serverStop => 'Tắt máy chủ';

  @override
  String get serverAddress => 'Địa chỉ';

  @override
  String get serverFolder => 'Thư mục phát';

  @override
  String get serverHint =>
      'Tìm thiết bị này trong app phát nhạc DLNA (PureBit, UAPP, Poweramp).';

  @override
  String get serverCopied => 'Đã sao chép địa chỉ';

  @override
  String selectionCount(int count) {
    return '$count đã chọn';
  }

  @override
  String batchSkippedDownloaded(int count) {
    return 'Bỏ qua $count bài đã tải';
  }

  @override
  String get alreadyInDownloadQueue => 'Đã có trong hàng đợi';

  @override
  String get saveFolderCoverTitle => 'Lưu ảnh bìa thành folder.jpg';

  @override
  String batchSkippedQueued(int count) {
    return 'Bỏ qua $count bài đã có trong hàng đợi';
  }

  @override
  String get queueServerBusy => 'Máy chủ đang bận. Thử lại sau ít phút.';

  @override
  String get queueClockSkew => 'Kiểm tra ngày giờ trên điện thoại rồi thử lại.';

  @override
  String get queueRateLimited => 'Gửi quá nhiều yêu cầu. Hãy thử lại sau.';

  @override
  String get queueTransferPending =>
      'Máy chủ còn đang chuẩn bị bài này. Thử lại sau ít phút.';

  @override
  String queueNotFoundOnProvider(String provider) {
    return 'Không tìm thấy trên $provider';
  }

  @override
  String queueNotFoundOnSources(int count) {
    return 'Không tìm thấy trên $count nguồn';
  }

  @override
  String queueTriedProvider(String provider) {
    return 'Đã thử $provider';
  }

  @override
  String queueSourcesTried(int count) {
    return 'Đã thử $count nguồn';
  }

  @override
  String batchAddedToQueue(int count) {
    return 'Đã thêm $count bài vào hàng đợi';
  }

  @override
  String get selectionClear => 'Bỏ chọn';

  @override
  String get loadingSharedLink => 'Đang tải link đã chia sẻ...';

  @override
  String get shareUrlNotRecognized => 'Không nhận ra link này';

  @override
  String get extensionVerificationOpened =>
      'Đã mở trình duyệt để xác thực nguồn này — xong là bài tự tải tiếp';

  @override
  String get extensionVerificationSucceeded =>
      'Xác thực xong — bài đang chờ sẽ tự tải tiếp';

  @override
  String get extensionVerificationFailed =>
      'Xác thực thất bại — vui lòng thử lại';

  @override
  String get recentSearches => 'Tìm kiếm gần đây';

  @override
  String get recentSearchesClear => 'Xóa tất cả';

  @override
  String get searchSourceAll => 'Tất cả';

  @override
  String get downloadAll => 'Tải tất cả';

  @override
  String get noTracksFound => 'Không tìm thấy bài hát';

  @override
  String get viewArtist => 'Xem nghệ sĩ';

  @override
  String get viewAlbum => 'Xem album';

  @override
  String get artistPopular => 'Phổ biến';

  @override
  String get artistAlbums => 'Album';

  @override
  String get artistSingles => 'Single & EP';

  @override
  String artistMonthlyListeners(String count) {
    return '$count người nghe mỗi tháng';
  }

  @override
  String get artistReleases => 'Mới phát hành';

  @override
  String get artistCompilations => 'Tuyển tập';

  @override
  String artistSectionCount(String title, int count) {
    return '$title ($count)';
  }

  @override
  String get inLibrary => 'Đã tải';

  @override
  String get downloadOptionsAll => 'Tải tất cả';

  @override
  String get downloadOptionsAlbumsOnly => 'Chỉ album';

  @override
  String get downloadOptionsSinglesOnly => 'Chỉ single & EP';

  @override
  String get downloadOptionsSelect => 'Chọn album';

  @override
  String get librarySearchHint => 'Tìm trong thư viện…';

  @override
  String get libraryNoResults => 'Không có kết quả';

  @override
  String get settingDownloadFolder => 'Thư mục tải về';

  @override
  String get settingFolderLayout => 'Cách xếp thư mục';

  @override
  String get settingFolderLayoutDesc => 'Cách nhóm file tải về vào thư mục';

  @override
  String get folderLayoutNone => 'Một thư mục duy nhất';

  @override
  String get folderLayoutArtist => 'Theo ca sĩ';

  @override
  String get folderLayoutAlbum => 'Theo album';

  @override
  String get folderLayoutArtistAlbum => 'Theo ca sĩ, rồi album';

  @override
  String get settingEmbedMetadata => 'Ghi thẻ metadata';

  @override
  String get settingEmbedMetadataDesc =>
      'Ghi thông tin (tên bài, ca sĩ, năm…) vào file';

  @override
  String get settingEmbedCover => 'Ghi ảnh bìa';

  @override
  String get settingEmbedCoverDesc => 'Nhúng ảnh bìa album vào thẻ file';

  @override
  String get settingEmbedLyrics => 'Ghi lời bài hát';

  @override
  String get settingEmbedLyricsDesc => 'Nhúng lời bài hát đồng bộ vào file';

  @override
  String get lrcSidecarTitle => 'Ghi file lời .lrc';

  @override
  String get lrcSidecarSubtitle =>
      'Lưu lời đồng bộ cạnh mỗi bản tải cho trình phát ngoài';

  @override
  String get settingDownloadFolderChange => 'Chạm để đổi';

  @override
  String get settingDownloadFolderUpdated => 'Đã cập nhật thư mục tải về';

  @override
  String get settingStoragePermissionTitle => 'Cần quyền truy cập bộ nhớ';

  @override
  String get settingStoragePermissionBody =>
      'Để lưu file vào thư mục bạn chọn, hãy cấp quyền \"Truy cập tất cả tệp\" cho Flaive trong cài đặt hệ thống.';

  @override
  String get settingStoragePermissionOpen => 'Mở cài đặt';

  @override
  String get commonCancel => 'Huỷ';

  @override
  String get fallbackSourcesTitle => 'Nguồn dự phòng';

  @override
  String get fallbackSourcesHeader =>
      'Các nguồn bỏ chọn sẽ không được dùng khi tải dự phòng.';

  @override
  String get homeFeedSourceTitle => 'Nguồn gợi ý';

  @override
  String get homeFeedSourceSubtitle => 'Extension cung cấp gợi ý ở màn Tìm';

  @override
  String get homeFeedSourceAuto => 'Tự động (nguồn đầu tiên)';

  @override
  String get homeFeedSourceOffLabel => 'Tắt';

  @override
  String queueDownloadedVia(String service) {
    return 'Đã tải qua $service';
  }

  @override
  String queueDownloadedViaFallback(String service, String original) {
    return 'Đã tải qua $service (dự phòng từ $original)';
  }

  @override
  String get lyricsTitle => 'Lời bài hát';

  @override
  String get lyricsNotFound => 'Không tìm thấy lời cho bài này.';

  @override
  String get lyricsInstrumental => 'Bản nhạc không lời';

  @override
  String get viewLyrics => 'Xem lời bài hát';

  @override
  String get extensionVerificationHelpTitleManual => 'Xác thực nguồn này';

  @override
  String get extensionVerificationHelpTitleWaiting => 'Đang chờ xác thực';

  @override
  String get extensionVerificationHelpMessageManual =>
      'Không mở được trình duyệt tự động. Hãy sao chép liên kết bên dưới và mở để hoàn tất xác thực, sau đó thử tải lại.';

  @override
  String get extensionVerificationHelpMessageWaiting =>
      'Hoàn tất xác thực trong trình duyệt. Nếu trang báo Verified mà không tự quay lại, bấm Copy link trên trang đó rồi dán vào đây. Nếu trang không mở, dùng liên kết bên dưới.';

  @override
  String get extensionVerificationCopyLink => 'Sao chép liên kết';

  @override
  String get extensionVerificationPasteLink => 'Dán link quay lại';

  @override
  String get extensionVerificationNoReturnLink =>
      'Chưa có link quay lại trong bộ nhớ tạm. Bấm Copy link trên trang xác thực rồi dán lại.';

  @override
  String get extensionVerificationOpenBrowser => 'Mở trong trình duyệt';

  @override
  String get extensionVerificationClose => 'Đóng';

  @override
  String get extensionVerificationLinkCopied => 'Đã sao chép liên kết';

  @override
  String extensionUpdatesAvailable(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Có $count bản cập nhật extension',
      one: 'Có 1 bản cập nhật extension',
    );
    return '$_temp0';
  }

  @override
  String get extensionUpdateAll => 'Cập nhật tất cả';

  @override
  String extensionUpdateTo(String version) {
    return 'Cập nhật lên v$version';
  }

  @override
  String extensionUpdateNote(String version) {
    return 'Có bản mới v$version';
  }

  @override
  String get extensionUpdating => 'Đang cập nhật extension…';

  @override
  String get extensionUpdated => 'Đã cập nhật extension';

  @override
  String get extensionUpdateFailed => 'Cập nhật thất bại';

  @override
  String get previewPlay => 'Nghe thử';

  @override
  String get previewStop => 'Dừng nghe thử';

  @override
  String get previewUnavailable => 'Không nghe thử được';

  @override
  String get onbNext => 'Tiếp';

  @override
  String get onbSkip => 'Bỏ qua';

  @override
  String get onbLater => 'Để sau';

  @override
  String get onbGetStarted => 'Bắt đầu';

  @override
  String get onbWelcomeSubtitle =>
      'Tải nhạc lossless FLAC chuẩn gốc, ngay trên điện thoại.';

  @override
  String get onbPrepTitle => 'Chuẩn bị tải nhạc';

  @override
  String get onbPrepDesc => 'Cấp quyền và chọn nơi lưu — chỉ một lần.';

  @override
  String get onbPermStorage => 'Quyền lưu trữ';

  @override
  String get onbPermStorageDesc => 'Truy cập tất cả tệp';

  @override
  String get onbPermNotif => 'Thông báo';

  @override
  String get onbPermNotifDesc => 'Tiến trình tải chạy nền';

  @override
  String get onbFolder => 'Thư mục tải';

  @override
  String get onbGrant => 'Cấp';

  @override
  String get onbEnable => 'Bật';

  @override
  String get onbChange => 'Đổi';

  @override
  String get onbChoose => 'Chọn';

  @override
  String get onbSourcesTitle => 'Cài nguồn tải';

  @override
  String get onbSourcesDesc =>
      'Nhạc đến từ extension — app không có nguồn sẵn. Cài ít nhất một nguồn loại \'download\' để bắt đầu.';

  @override
  String get onbSourcesStep1 => 'Mở Cài đặt → Nguồn & Extension → Khám phá';

  @override
  String get onbSourcesStep2 => 'Lọc \'download\' rồi bấm Cài trên một nguồn';

  @override
  String get onbSourcesStep3 =>
      'Bật nguồn; nếu chấm vàng, xác thực qua trình duyệt';

  @override
  String get onbSourcesOpen => 'Mở Nguồn & Extension';

  @override
  String get onbSourcesWarn =>
      'Chưa có nguồn download — chưa tải được nhạc cho tới khi bạn thêm một nguồn.';

  @override
  String get onbVerifyTitle => 'Xác thực Lossless';

  @override
  String get onbVerifyDesc =>
      'Phân tích phổ tần để phát hiện bản giả lossless chuyển mã từ MP3.';

  @override
  String get onbVerifyVerdictSub => 'Phổ trải đến 22 kHz, không thấy vách cắt';

  @override
  String get onbCastTitle => 'Phát qua thiết bị';

  @override
  String get onbCastDesc =>
      'Cast nhạc lossless sang TV, loa hay ampli DLNA trong cùng Wi-Fi.';

  @override
  String get onbCastExampleTv => 'TV phòng khách';

  @override
  String get onbCastExampleSpeaker => 'Loa phòng ngủ';

  @override
  String get onbCastPlaying => 'ĐANG PHÁT';

  @override
  String get onbReady => 'Sẵn sàng rồi — chúc bạn nghe vui!';

  @override
  String requiresEngine(String version) {
    return 'Cần engine $version';
  }

  @override
  String get logsTitle => 'Nhật ký';

  @override
  String get logsAll => 'Tất cả';

  @override
  String get logsWarnPlus => 'Cảnh báo trở lên';

  @override
  String get logsError => 'Lỗi';

  @override
  String get logsCopyAll => 'Sao chép tất cả';

  @override
  String get logsClear => 'Xóa nhật ký';

  @override
  String get logsCopied => 'Đã sao chép nhật ký';

  @override
  String get logsEmpty => 'Chưa có nhật ký';

  @override
  String logsAppVersion(String version) {
    return 'Ứng dụng $version';
  }

  @override
  String logsEngineVersion(String version) {
    return 'Engine $version';
  }

  @override
  String get logsVersionUnavailable => 'Không đọc được phiên bản ứng dụng';

  @override
  String get fileSettingsTitle => 'Tên tệp và tag nghệ sĩ';

  @override
  String get filenameTemplateTitle => 'Mẫu tên tệp';

  @override
  String get albumFolderTemplateTitle => 'Mẫu thư mục album';

  @override
  String get artistTagModeTitle => 'Cách ghi tag nghệ sĩ';

  @override
  String get artistTagJoined => 'Gộp tên nghệ sĩ';

  @override
  String get artistTagSplitVorbis => 'Nhiều giá trị (định dạng Vorbis)';

  @override
  String get artistTagPrimary => 'Chỉ nghệ sĩ chính';

  @override
  String get artistTagModeDescription =>
      'Nhiều giá trị ghi riêng từng nghệ sĩ trong FLAC, Ogg và Opus. Các định dạng khác gộp tên nghệ sĩ. Chỉ nghệ sĩ chính giữ tên đầu tiên.';

  @override
  String get metadataSeparatorsDescription =>
      'Dấu phân cách cho tag của tệp tải xuống. Để trống để giữ giá trị từ nguồn. Tối đa 16 ký tự, không dùng ký tự điều khiển.';

  @override
  String get separatorArtist => 'Dấu phân cách nghệ sĩ';

  @override
  String get separatorAlbumArtist => 'Dấu phân cách nghệ sĩ album';

  @override
  String get separatorComposer => 'Dấu phân cách nhạc sĩ';

  @override
  String get separatorGenre => 'Dấu phân cách thể loại';

  @override
  String get separatorOriginal => 'Giữ giá trị từ nguồn';

  @override
  String get separatorError =>
      'Dùng tối đa 16 ký tự, không dùng ký tự điều khiển.';

  @override
  String get downloadTagsTitle => 'Tag ghi vào tệp';

  @override
  String get downloadTagsDescription =>
      'Tắt tag nào thì bài tải mới sẽ không có tag đó. Tệp đã có không bị thay đổi.';

  @override
  String get downloadTagGenre => 'Thể loại';

  @override
  String get downloadTagComposer => 'Nhạc sĩ';

  @override
  String get downloadTagComment => 'Ghi chú';

  @override
  String get downloadTagLabel => 'Hãng đĩa';

  @override
  String get downloadTagCopyright => 'Bản quyền';

  @override
  String get downloadTagIsrcHint =>
      'Khi tắt, một số bài trùng có thể bị tải lại.';

  @override
  String get templateDefault => 'Mặc định (giữ cách hiện tại)';

  @override
  String get templateCustom => 'Tùy chỉnh';

  @override
  String get templatePlaceholderError =>
      'Dùng các biến được hỗ trợ và đóng đủ dấu ngoặc nhọn.';

  @override
  String get templatePathError =>
      'Tên tệp không chứa / hoặc \\. Thư mục phải là đường dẫn tương đối, không có phần rỗng, . hoặc ..';

  @override
  String get templateEmptyError =>
      'Nhập mẫu tạo ra tên không rỗng (tối đa 1024 ký tự).';

  @override
  String get templatePlaceholders => 'Các biến được hỗ trợ:';

  @override
  String templatePaddingHelp(String examples) {
    return 'Đệm số: $examples (1–9 chữ số). Date dùng ngày phát hành từ nguồn.';
  }

  @override
  String get templateFolderHelp =>
      'Thay thế cách chia thư mục. Dùng / để chia các cấp. Giá trị metadata không tạo thêm cấp thư mục.';

  @override
  String get templateDiscSafety =>
      'Với album nhiều đĩa, mẫu tên tệp tùy chỉnh thiếu biến disc sẽ tự thêm số đĩa và dấu - ở đầu. Thư viện ưu tiên tag để lấy tên bài khi dùng tên tệp tùy chỉnh.';

  @override
  String get templatePreviewSingle => 'Xem trước · một đĩa';

  @override
  String get templatePreviewMulti => 'Xem trước · nhiều đĩa';

  @override
  String get queuePause => 'Tạm dừng hàng đợi';

  @override
  String get queueResume => 'Tiếp tục tải';

  @override
  String get queuePaused => 'Đã tạm dừng — các bài đang tải sẽ hoàn tất';

  @override
  String get queueWaitingWifi => 'Đang chờ Wi-Fi';

  @override
  String get queueClearCompleted => 'Xóa các mục đã tải xong';

  @override
  String get queueRetryAllFailed => 'Thử lại tất cả bài tải lỗi';

  @override
  String get settingSimultaneousDownloads => 'Số bài tải cùng lúc';

  @override
  String get settingWifiOnly => 'Chỉ tải qua Wi-Fi';

  @override
  String get settingWifiOnlyDescription =>
      'Chờ kết nối Wi-Fi không tính phí trước khi tải bài tiếp theo.';

  @override
  String get lyricsSettingsTitle => 'Lời bài hát';

  @override
  String get lyricsSettingsDescription => 'Nguồn lời, tùy chọn tải và cách lưu';

  @override
  String get lyricsProviderOrder => 'Thứ tự nguồn lời';

  @override
  String get lyricsProviderOrderDescription =>
      'Kéo để đổi thứ tự. Cần bật ít nhất một nguồn lời.';

  @override
  String get lyricsEngineDefaults => 'Dùng thứ tự mặc định của engine';

  @override
  String get lyricsSaveMode => 'Lưu lời bài hát';

  @override
  String get lyricsModeEmbed => 'Nhúng vào tệp âm thanh';

  @override
  String get lyricsModeExternal => 'Lưu thành tệp .lrc';

  @override
  String get lyricsModeBoth => 'Nhúng và lưu tệp .lrc';

  @override
  String get lyricsModeOff => 'Không lưu';

  @override
  String get lyricsTranslation => 'Bản dịch từ NetEase';

  @override
  String get lyricsRomanization => 'Phiên âm Latin từ NetEase';

  @override
  String get lyricsMultiPerson => 'Tách giọng hát trong lời đồng bộ từng từ';

  @override
  String get lyricsPreferBestTiming => 'Ưu tiên lời có timing tốt nhất';

  @override
  String get lyricsPreferBestTimingSubtitle =>
      'Khi tắt, lấy lời từ nguồn đầu tiên có kết quả theo thứ tự ưu tiên.';

  @override
  String get lyricsAppleWordSync => 'Đồng bộ từng từ Apple Music (ELRC)';

  @override
  String get lyricsMusixmatchLanguage => 'Ngôn ngữ Musixmatch';

  @override
  String get lyricsLanguageHint =>
      'Mã ngôn ngữ (vd. vi, en); để trống để tự chọn';

  @override
  String get lyricsSettingsError =>
      'Chưa áp dụng được cài đặt lời bài hát. Vui lòng thử lại.';

  @override
  String get downloadHistory => 'Lịch sử tải';

  @override
  String get historyEmpty => 'Chưa có lịch sử tải';

  @override
  String get historySearchHint => 'Tìm tên bài hoặc nghệ sĩ';

  @override
  String get historyRemove => 'Xóa khỏi lịch sử';

  @override
  String get historyOpenLocation => 'Mở vị trí tệp';

  @override
  String get historyLocationUnavailable => 'Không thể mở vị trí tệp';

  @override
  String get historyError => 'Không thể tải lịch sử tải xuống';

  @override
  String get historyDownloaded => 'Đã tải';

  @override
  String get historyNext => 'Trang sau';

  @override
  String get historyPrevious => 'Trang trước';

  @override
  String get batchRefreshMetadata => 'Làm mới thông tin bài hát';

  @override
  String get batchRefreshAlbum => 'Làm mới thông tin album';

  @override
  String get librarySelectAll => 'Chọn tất cả';

  @override
  String get librarySelectAlbum => 'Chọn cả album';

  @override
  String get batchRefreshCancelled => 'Đã hủy làm mới';

  @override
  String get batchRefreshCancelling => 'Đang hoàn tất tệp hiện tại…';

  @override
  String get batchRefreshDismiss => 'Đóng';

  @override
  String get batchRefreshErrors => 'Xem các tệp bị lỗi';

  @override
  String librarySelectedCount(int count) {
    return 'Đã chọn $count bài';
  }

  @override
  String batchRefreshProgress(int completed, int total) {
    return 'Đang làm mới $completed/$total';
  }

  @override
  String batchRefreshSummary(int success, int total, int failed) {
    return 'Đã làm mới $success/$total · $failed tệp bị lỗi';
  }

  @override
  String get reorganizeTitle => 'Sắp xếp lại tệp đã tải';

  @override
  String get reorganizeExisting => 'Áp dụng cho tệp đã tải…';

  @override
  String get reorganizeApply => 'Áp dụng thay đổi';

  @override
  String get reorganizeMoved => 'Đã di chuyển';

  @override
  String get reorganizeSkipped => 'Đã bỏ qua';

  @override
  String reorganizeFailed(String error) {
    return 'Thất bại: $error';
  }

  @override
  String get reorganizeReady => 'Sẽ di chuyển';

  @override
  String get reorganizeUnchanged => 'Không thay đổi';

  @override
  String get reorganizeConflict => 'Trùng đường dẫn — bỏ qua';

  @override
  String get reorganizeMissing => 'Không tìm thấy tệp — bỏ qua';

  @override
  String get reorganizeUnsafe =>
      'Ngoài thư mục tải xuống hoặc đường dẫn không an toàn — bỏ qua';

  @override
  String get reorganizeBusy =>
      'Chờ tải xuống và cập nhật tệp hoàn tất rồi thử lại.';

  @override
  String get libraryBusyHint =>
      'Thư viện đang bận. Chờ tải xuống hoặc cập nhật tệp hoàn tất.';

  @override
  String get reorganizeCancelled =>
      'Đã hủy. Các tệp đã di chuyển được giữ nguyên.';

  @override
  String reorganizePreview(int ready, int unchanged, int conflicts) {
    return '$ready tệp sẽ di chuyển · $unchanged tệp không đổi · $conflicts tệp trùng đường dẫn. Kiểm tra đường dẫn trước khi áp dụng. Chỉ gồm tệp đã tải có trong lịch sử.';
  }

  @override
  String reorganizeProgress(int done, int total) {
    return 'Đang di chuyển $done/$total';
  }

  @override
  String reorganizeSummary(int moved, int skipped) {
    return 'Đã di chuyển $moved tệp · bỏ qua $skipped tệp';
  }

  @override
  String reorganizeError(String error) {
    return 'Không thể sắp xếp lại tệp: $error';
  }

  @override
  String get downloadRedownloadFakeHiRes => 'Tải lại bản Hi-Res giả';

  @override
  String get downloadRedownloadFakeHiResSubtitle =>
      'Nếu file 24-bit thực chất là 16-bit, tự tải bản CD thay thế';

  @override
  String get queueReplacedFakeHiRes =>
      'Đã thay bản Hi-Res giả bằng chất lượng CD';

  @override
  String get downloadAutoConvert => 'Tự chuyển đổi sau khi tải';

  @override
  String get downloadAutoConvertSubtitle =>
      'Chuyển đổi nhạc lossless sau khi kiểm tra. Giới hạn chỉ giảm độ phân giải. Định dạng lossy và ALAC sẽ thay thế (xoá) file FLAC gốc.';

  @override
  String get downloadAutoConvertFormat => 'Định dạng đầu ra';

  @override
  String get downloadAutoConvertMaxBitDepth => 'Độ sâu bit tối đa';

  @override
  String get downloadAutoConvertMaxSampleRate => 'Tần số lấy mẫu tối đa';

  @override
  String get downloadAutoConvertKeepOriginal => 'Giữ nguyên';

  @override
  String get downloadAutoConvertBitrate => 'Tốc độ bit';

  @override
  String get extSettingsTitle => 'Cài đặt tiện ích';

  @override
  String get extSettingsLoadFailed => 'Không thể tải cài đặt tiện ích';

  @override
  String get extSettingsSaveFailed => 'Không thể lưu cài đặt tiện ích';

  @override
  String get extSettingNotSet => 'Chưa đặt';

  @override
  String get extSettingRequiredEmpty => 'Giá trị bắt buộc đang trống';

  @override
  String get extSettingInvalidNumber => 'Nhập số hợp lệ';

  @override
  String get extActionFailed => 'Thao tác tiện ích thất bại';

  @override
  String get extAuthOpenFailed => 'Không thể mở liên kết đăng nhập';

  @override
  String get audioAnalysisSaveSpectrogram => 'Lưu ảnh phổ âm thanh';

  @override
  String audioAnalysisSpectrogramSaved(String fileName) {
    return 'Đã lưu ảnh phổ âm thanh vào $fileName';
  }

  @override
  String get audioAnalysisSpectrogramSaveFailed =>
      'Không thể lưu ảnh phổ âm thanh';

  @override
  String get useAlbumArtistForFoldersTitle => 'Dùng nghệ sĩ album cho thư mục';

  @override
  String get usePrimaryArtistOnlyTitle => 'Chỉ dùng nghệ sĩ chính';

  @override
  String get filterContributingArtistsInAlbumArtistTitle =>
      'Lọc nghệ sĩ góp mặt trong nghệ sĩ album';

  @override
  String get filterContributingArtistsInAlbumArtistHelp =>
      'Chỉ giữ nghệ sĩ album chính trong thư mục và metadata.';

  @override
  String get separateSinglesTitle => 'Tách đĩa đơn';

  @override
  String get albumFolderStructureTitle => 'Cấu trúc thư mục album';

  @override
  String get albumFolderArtistAlbum => 'Albums / Nghệ sĩ / Album; Singles';

  @override
  String get albumFolderArtistYearAlbum =>
      'Albums / Nghệ sĩ / [Năm] Album; Singles';

  @override
  String get albumFolderAlbumOnly => 'Albums / Album; Singles';

  @override
  String get albumFolderYearAlbum => 'Albums / [Năm] Album; Singles';

  @override
  String get albumFolderArtistAlbumSingles =>
      'Nghệ sĩ / Album; Nghệ sĩ / Singles';

  @override
  String get albumFolderArtistAlbumFlat =>
      'Nghệ sĩ / Album; đĩa đơn trong Nghệ sĩ';

  @override
  String get singleFilenameTemplateTitle => 'Mẫu tên tệp đĩa đơn';

  @override
  String get folderRulesSinglePreview => 'Xem trước đĩa đơn';

  @override
  String get createPlaylistFolderTitle => 'Tạo thư mục danh sách phát';

  @override
  String get folderLayoutPlaylist => 'Danh sách phát';

  @override
  String get exportM3u8 => 'Xuất M3U8';

  @override
  String playlistExportDone(int count, int total) {
    return 'Đã xuất $count trong $total bài hát';
  }

  @override
  String get playlistExportFailed => 'Không thể xuất M3U8';

  @override
  String copyServiceLink(String service) {
    return 'Sao chép liên kết $service';
  }

  @override
  String copiedServiceLink(String service) {
    return 'Đã sao chép liên kết $service';
  }

  @override
  String get historyFindMoved => 'Tìm bản tải đã chuyển thư mục';

  @override
  String get historyFindMovedDescription =>
      'Tìm tệp đã chuyển cùng thư mục tải xuống. Cấu trúc thư mục và tên tệp phải giữ nguyên.';

  @override
  String historyFindMovedResult(int relinked, int missing) {
    return 'Đã liên kết lại $relinked; còn thiếu: $missing.';
  }

  @override
  String get librarySort => 'Sắp xếp thư viện';

  @override
  String get librarySortTitle => 'Tiêu đề';

  @override
  String get librarySortSizeDesc => 'Kích thước tệp (lớn nhất trước)';

  @override
  String get librarySortSizeAsc => 'Kích thước tệp (nhỏ nhất trước)';

  @override
  String libraryScanFailureCount(int count) {
    return 'Không đọc được $count tệp';
  }

  @override
  String get queueEmptyTitle => 'Chưa có bài nào đang tải';

  @override
  String get queueEmptyBody =>
      'Tìm bài hát, album hoặc dán link. Mỗi file tải về sẽ được kiểm tra phổ.';

  @override
  String get queueEmptyAction => 'Tìm bài hát';

  @override
  String get settingsGroupSources => 'Nguồn';

  @override
  String get settingsGroupDownloads => 'Tải về';

  @override
  String get settingsGroupQuality => 'Chất lượng & xác minh';

  @override
  String get settingsGroupApp => 'Ứng dụng';

  @override
  String get aboutTitle => 'Giới thiệu';

  @override
  String get aboutLicenses => 'Giấy phép';

  @override
  String get aboutGitHub => 'GitHub';

  @override
  String get linkOpenFailed => 'Không thể mở liên kết';

  @override
  String get sourcesCompact => 'nguồn';

  @override
  String get serverConnectFrom => 'KẾT NỐI TỪ';

  @override
  String get serverHelpDlna => 'TV và loa kết nối qua DLNA.';

  @override
  String verdictCutoff(String value) {
    return 'Ngưỡng cắt $value';
  }

  @override
  String get archiveQualityHigh => 'Cao';

  @override
  String get archiveQualityLight => 'Nhẹ';

  @override
  String get archiveStreamOnly =>
      'Archive.org chỉ cho nghe bài này, không cho tải';

  @override
  String get importTitle => 'Nhập từ link';

  @override
  String get importHint => 'Link hoặc mã 1234-5678';

  @override
  String get importPaste => 'Dán và mở';

  @override
  String get importHelp =>
      'Dán link Google Drive, transfer.it, Archive.org hoặc mã Downcode. Bài hát trong file .zip hoặc .rar được liệt kê mà không cần tải cả file.';

  @override
  String get importLoading => 'Đang đọc danh sách bài...';

  @override
  String get importDownloadAll => 'Tải tất cả';

  @override
  String get importDownloadAlbum => 'Tải album';

  @override
  String importAlbumCount(int count) {
    return '$count album';
  }

  @override
  String get importAlbumReading => 'Đang đọc danh sách...';

  @override
  String get importAlbumRetry => 'Thử lại';

  @override
  String importAlbumsFailed(int count) {
    return '$count album không đọc được';
  }

  @override
  String get importSelectAll => 'Chọn tất cả';

  @override
  String get importErrorGeneric => 'Không mở được link này';

  @override
  String get importErrorNetwork => 'Lỗi kết nối. Hãy thử lại.';

  @override
  String get importErrorNotFound =>
      'Link hoặc mã không tồn tại, hoặc đã bị xoá.';

  @override
  String get importErrorPrivate =>
      'Link này chưa công khai. Hãy nhờ chủ file bật chia sẻ cho bất kỳ ai có link.';

  @override
  String get importErrorQuota => 'File này đã hết lượt tải. Hãy thử lại sau.';

  @override
  String get importErrorExpired => 'Link này đã hết hạn.';

  @override
  String get importErrorPassword => 'Chưa hỗ trợ link có mật khẩu.';

  @override
  String get importErrorLocked => 'Cần mật khẩu để mở.';

  @override
  String get importErrorWrongPassword => 'Sai mật khẩu.';

  @override
  String get importEnterPassword => 'Nhập mật khẩu';

  @override
  String get importPasswordHint => 'Mật khẩu giải nén';

  @override
  String get importPasswordNote =>
      'Mật khẩu đúng sẽ được thử cho các album còn lại.';

  @override
  String get importUnlock => 'Mở';

  @override
  String get importErrorUnsupported => 'Chưa hỗ trợ loại link hoặc file này.';

  @override
  String get importErrorCorrupt => 'File bị hỏng hoặc không đầy đủ.';

  @override
  String get importErrorStorage =>
      'Máy không đủ chỗ trống để tải và giải nén album này.';

  @override
  String get importErrorEmpty => 'Không tìm thấy bài hát nào.';

  @override
  String get importErrorNeedsArchive =>
      'Hãy cài nguồn Archive.org trong Cài đặt để mở link này.';

  @override
  String importSongCount(int count) {
    return '$count bài';
  }

  @override
  String importSkipped(int count) {
    return '$count mục không đọc được';
  }

  @override
  String get whatsNewTitle => 'Có gì mới';

  @override
  String get whatsNewDone => 'Xong';

  @override
  String get whatsNewImportTitle => 'Nhập nhạc từ link';

  @override
  String get whatsNewImportBody =>
      'Dán link Google Drive, transfer.it hoặc Downcode để tải về máy.';

  @override
  String get whatsNewTagsTitle => 'Chọn tag khi tải';

  @override
  String get whatsNewTagsBody => 'Tự chọn thông tin ghi vào file nhạc.';

  @override
  String get whatsNewLookTitle => 'Giao diện mới';

  @override
  String get whatsNewLookBody =>
      'Ảnh bìa lớn ở trang Tìm, album, nghệ sĩ và hàng đợi.';

  @override
  String get whatsNewCancelTitle => 'Huỷ tải gọn hơn';

  @override
  String get whatsNewCancelBody =>
      'Bấm huỷ là bài dừng ngay và nằm chờ để bạn tải lại.';

  @override
  String get whatsNewSourcesTitle => 'Dùng được các nguồn mới nhất';

  @override
  String get whatsNewSourcesBody =>
      'Mở Cài đặt › Nguồn & Extension để cập nhật nguồn đang dùng.';

  @override
  String get whatsNewAlbumsTitle => 'Tải cả album từ link';

  @override
  String get whatsNewAlbumsBody => 'Mở được cả file nén có mật khẩu.';

  @override
  String get whatsNewFixes => 'Sửa lỗi và chạy ổn định hơn.';

  @override
  String get trackRedownload => 'Tải lại';

  @override
  String albumMinutes(int count) {
    return '$count phút';
  }

  @override
  String libraryCountSize(int count, String size) {
    return '$count bài · $size';
  }

  @override
  String get feedOpenAlbum => 'Xem album';

  @override
  String get feedOpenArtist => 'Xem nghệ sĩ';

  @override
  String get feedOpenPlaylist => 'Xem playlist';

  @override
  String get loading => 'Đang tải dữ liệu';
}
