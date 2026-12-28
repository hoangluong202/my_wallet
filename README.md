# My Wallet

My Wallet là ứng dụng Flutter/Dart ghi chép tài chính cá nhân. Ứng dụng hiện có các khu vực ví, giao dịch, danh mục, ngân sách và dashboard. Dữ liệu nghiệp vụ được lưu cục bộ bằng Drift/SQLite.

## Trạng thái sản phẩm

- Giai đoạn hiện tại hướng tới sử dụng cá nhân, ưu tiên Android và hoạt động offline.
- Chưa yêu cầu cloud sync, backup/restore, export, savings goals hoặc hỗ trợ nhiều người dùng.
- App hiện vào thẳng luồng nghiệp vụ mà không cần sign-in; mã auth cũ vẫn còn trong feature `auth` nhưng không được đăng ký vào startup/DI hiện tại.
- Firestore có trong dependencies/DI, nhưng chưa xác nhận có đồng bộ dữ liệu nghiệp vụ. Không dựa vào README này để kết luận rằng cloud sync đang hoạt động.

## Tài liệu dự án

- [Project context](docs/PROJECT_CONTEXT.md): mục tiêu, người dùng, phạm vi và giới hạn.
- [Business rules](docs/BUSINESS_RULES.md): quy tắc nghiệp vụ đã xác nhận và đối chiếu AS-IS.
- [Gap analysis](docs/GAP_ANALYSIS.md): sai khác, rủi ro dữ liệu và các điểm cần kiểm chứng.
- [Implementation plan](docs/IMPLEMENTATION_PLAN.md): thứ tự đề xuất, đầu ra, tiêu chí hoàn tất và các quyết định thiết kế cần chốt trước code.

## Cấu trúc mã

- `lib/core/`: DI, router, theme, tiện ích và widgets dùng chung.
- `lib/database/`: Drift database, tables và DAOs.
- `lib/features/`: feature theo các lớp presentation, domain và data.
- `test/`: unit/widget tests hiện có.

Chi tiết kiến trúc và coding conventions nằm trong `AGENTS.md`.
