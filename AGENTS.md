# Hướng dẫn làm việc trong dự án My Wallet

## Tổng quan dự án

Đây là ứng dụng quản lý tài chính cá nhân viết bằng Flutter/Dart. Các nghiệp vụ hiện có gồm đăng nhập Google qua Firebase Auth, quản lý ví, giao dịch, danh mục, ngân sách và dashboard biểu đồ. Dữ liệu nghiệp vụ được lưu cục bộ bằng Drift/SQLite. Firebase Firestore có trong dependencies và được khởi tạo/đăng ký DI; chưa thấy luồng đồng bộ Firestore trong các repository nghiệp vụ hiện tại. Không mô tả hoặc giả định rằng đồng bộ cloud đã được triển khai.

Manifest yêu cầu Dart SDK `^3.9.2`; `pubspec.yaml` không ghim phiên bản Flutter cụ thể.

## Kiến trúc và cấu trúc thư mục

- `lib/main.dart`, `lib/app.dart`, `lib/main_scaffold.dart`: khởi tạo Firebase/DI, cấu hình MaterialApp và khung tab chính.
- `lib/core/`: DI (`di/`), điều hướng (`router/`), theme, constants, extensions, utilities và widgets dùng chung.
- `lib/features/<feature>/`: mã theo feature. Các feature chính là `auth`, `transactions`, `wallets`, `categories`, `budget`; `user` hiện có presentation.
- Trong feature, cấu trúc đang dùng gồm `presentation/`, `domain/` và `data/`. Presentation có thể chia tiếp thành `list/`, `form/`, `detail/`, `viewmodel/`, `widgets/`.
- `lib/database/`: Drift database, bảng và DAO dùng chung.
- `test/`: widget/unit tests.

Khi thêm code, bám theo cấu trúc gần nhất của feature tương ứng và giữ phần UI, nghiệp vụ, persistence ở đúng vai trò mà source hiện tại đã dùng. Không tạo lại tầng hoặc thay đổi kiến trúc toàn dự án nếu task không yêu cầu.

## Coding conventions

- Dùng tên file `snake_case.dart`, class/enum `PascalCase`, biến/hàm/field `camelCase`.
- Ưu tiên tên rõ vai trò theo mẫu hiện có: `*Page`, `*ViewModel`, `*Repository`, `*RepositoryImpl`, `*Model`, `*ViewData`, `*Dao`.
- Giữ import theo package hoặc relative theo quy ước của thư mục đang sửa; tránh đổi hàng loạt cách import.
- Giữ null-safety, constructor `required` cho dữ liệu bắt buộc và widget `const` khi phù hợp với pattern hiện tại.
- Dự án bật `flutter_lints` mặc định qua `analysis_options.yaml`; không tự thêm hoặc tắt lint toàn cục nếu không được yêu cầu.
- Hạn chế `print()` trong code ứng dụng; source hiện có chỗ dùng `print`, nên không nhân rộng pattern này.

## State management và dependency injection

- State UI hiện dùng `ChangeNotifier` với các ViewModel theo feature; widget lắng nghe bằng `ListenableBuilder` hoặc `StreamBuilder` tùy nguồn state.
- Dữ liệu Drift có DAO/repository trả về `Future` hoặc `Stream`; ưu tiên dùng luồng repository hiện có thay vì truy cập DAO trực tiếp từ widget.
- Đăng ký dependency trong `lib/core/di/injector.dart` bằng GetIt, theo vòng đời phù hợp với cách đăng ký hiện tại: database/repository thường là singleton, ViewModel thường là factory; `AuthViewModel` hiện là singleton.
- Constructor-inject các dependency vào repository/ViewModel. Không tự đưa package state management hay DI khác vào dự án.
- Nếu thêm dependency mới, chỉ cập nhật cấu hình DI liên quan; không khởi tạo service toàn cục mới trong widget.

## Quy tắc phát triển feature mới

1. Xác định feature hiện hữu gần nhất và theo cấu trúc `presentation` / `domain` / `data` mà feature đó đang dùng.
2. Định nghĩa entity/domain model cho dữ liệu nghiệp vụ; dùng model/mapping riêng nếu cần chuyển đổi giữa Drift và domain, theo pattern của `wallets`, `categories`, `transactions`, `budget`.
3. Khai báo contract repository và implementation trong `data/repositories/`; để UI gọi ViewModel thay vì DAO.
4. Nếu cần persistence mới, cập nhật bảng/DAO/`AppDatabase` và migration có chủ đích. Tăng `schemaVersion` và xử lý nâng cấp từ schema cũ; không chỉ sửa table definition.
5. Tạo ViewModel theo pattern `ChangeNotifier` hiện có và đăng ký tại injector nếu được lấy từ GetIt.
6. Tạo route trong `AppRouter` nếu màn hình cần điều hướng tập trung; hiện các màn hình cũng có thể dùng `Navigator` trực tiếp theo pattern đang có.
7. Nếu nghiệp vụ cập nhật nhiều bảng cần giữ nhất quán, dùng transaction database như các repository hiện có.
8. Thêm tests tương ứng với logic hoặc widget đã thay đổi.

Các bước này mô tả pattern repo hiện tại, không phải yêu cầu tái cấu trúc feature cũ.

## Tái sử dụng widgets và services

- Widget dùng chung toàn ứng dụng đặt trong `lib/core/widgets/`; widget chỉ phục vụ một feature đặt trong `lib/features/<feature>/presentation/widgets/` hoặc thư mục presentation phù hợp.
- Trước khi tạo widget mới, kiểm tra `core/widgets/` và widgets cùng feature để tránh lặp lại form controls, dialog, header, picker và navigation components.
- Format tiền/ngày, input formatter, UUID và extension dùng chung đặt/được tái sử dụng từ `lib/core/utils/` và `lib/core/extensions/`.
- Service hạ tầng hiện được đại diện qua database/Firebase và được đăng ký trong GetIt. Chưa thấy lớp API client tổng quát; không tạo service giả định là đã tồn tại.
- Không đưa logic nghiệp vụ hoặc truy vấn database vào widget dùng chung.

## API và xử lý exceptions

- Các repository nghiệp vụ hiện truy cập Drift; `AuthRepository` xử lý Firebase Auth. Chưa thấy HTTP API client hoặc triển khai đồng bộ Firestore trong các repository nghiệp vụ.
- Khi làm việc với persistence/auth, giữ lời gọi qua repository contract và chuyển đổi dữ liệu tại data layer.
- Giữ nguyên nguyên nhân lỗi khi chuyển lỗi lên tầng trên; thông báo cho UI nên phù hợp với pattern ViewModel hiện có (`error`/kết quả thao tác). Không để UI tự truy vấn backend.
- Dùng transaction Drift cho chuỗi ghi cần nguyên tử. Không nuốt lỗi khiến UI báo thành công khi thao tác thất bại.
- Nếu sau này task yêu cầu API hoặc sync, kiểm tra lại schema, Firestore rules và cách xác thực trước khi triển khai; không suy ra rằng package `cloud_firestore` đã đồng nghĩa với sync đang hoạt động.

## Testing và validation

- Tests hiện dùng `flutter_test`; có test model, widget/component và một số luồng category/dashboard. Bổ sung hoặc cập nhật test gần với phần code thay đổi.
- Các lệnh validation thường dùng:

  ```bash
  flutter analyze
  flutter test
  flutter test test/<ten_test>.dart
  flutter run
  ```

- Drift code generation dùng `build_runner`; chỉ chạy khi thay đổi schema/DAO cần sinh mã:

  ```bash
  dart run build_runner build --delete-conflicting-outputs
  ```

- Lệnh build nền tảng thường dùng:

  ```bash
  flutter build apk
  flutter build appbundle
  flutter build ios
  flutter build macos
  flutter build windows
  flutter build linux
  ```

- Không có flavors/environment scheme riêng được xác nhận trong cấu hình đã rà soát; không tự thêm tham số flavor hoặc giả định file environment.
- Không chạy tests/build nếu task không yêu cầu validation hoặc hướng dẫn cấp cao hơn không yêu cầu.

## Bảo mật

- Không đọc, in, ghi vào log, commit hoặc đưa vào tài liệu giá trị secrets/credentials. Không mở các tệp cấu hình Firebase có thể chứa cấu hình nhạy cảm nếu không cần thiết cho task.
- Không hardcode token, password, private key hoặc thông tin xác thực vào Dart, test, assets hay tài liệu.
- Authentication hiện dùng Firebase Auth; Firestore rules trong repo giới hạn truy cập theo `request.auth.uid` cho các đường dẫn đã khai báo. Nếu thay đổi dữ liệu cloud hoặc rules, phải đối chiếu UID và đường dẫn thực tế; không nới quyền truy cập tùy tiện.
- Schema Drift hiện không có `userId` trên các bảng wallet/category/transaction/budget. Không tuyên bố rằng dữ liệu local đã được cô lập theo tài khoản; mọi thay đổi về phân quyền/phân vùng dữ liệu cần được yêu cầu rõ và xử lý có chủ đích.
- Không xóa local data khi đăng xuất hoặc đổi tài khoản nếu không có yêu cầu nghiệp vụ rõ ràng; hiện lời gọi xóa dữ liệu trong `AuthViewModel` đang bị comment.

## Phạm vi thay đổi

- Chỉ sửa các file cần thiết cho task được giao.
- Không tự ý đổi kiến trúc, dependencies, schema hoặc business logic ngoài phạm vi yêu cầu.
- Không commit, push hoặc deploy nếu chưa được yêu cầu rõ ràng.
