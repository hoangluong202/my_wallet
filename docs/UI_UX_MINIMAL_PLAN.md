# LMTrack · Kế hoạch cải thiện UI/UX tối giản

Đánh giá mã nguồn Flutter trên main tại `c7cb7a7`. Trọng tâm là Android, giao diện sáng và sử dụng cá nhân. Giữ tiếng Anh như ứng dụng hiện tại trong các ví dụ. Đây là đề xuất, chưa đo trên thiết bị thật và chưa thay đổi ứng dụng.

## 1. Ba việc quan trọng nhất

1. Khi mở app, biết đã chi bao nhiêu và còn bao nhiêu trong các hạn mức đã đặt.
2. Khi ghi một khoản chi, nhìn thấy số tiền, danh mục, ví và thao tác lưu ngay cả khi bàn phím mở.
3. Khi tra cứu, nhận ra giao dịch theo ngày phát sinh, ví và số tiền, đồng thời giữ được bộ lọc sau khi xem hoặc thêm giao dịch.

Giữ bốn tab và vị trí nút + để tận dụng thói quen hiện tại. Đổi User thành Manage vì đây là nơi quản lý ví, danh mục, công nợ và sao lưu. Không thêm tab biểu đồ, màn hình đăng nhập hoặc chức năng lịch sử ví trong đợt này.

## 2. Các điểm cần xử lý trước khi đổi kiểu hiển thị

| Vấn đề và bằng chứng | Quyết định đề xuất | Điều kiện nghiệm thu |
|---|---|---|
| `monthly_spending_comparison_card.dart` trong Home cộng expense và loan tới hôm nay. Biểu đồ tháng chỉ cộng expense cho cột chi. | Dùng Expense cho “Spent this month”. Nếu cần theo dõi tiền cho vay, giữ ở Debts and loans. Ghi rõ “Through today” và “vs same period last month”. | Chi 300.000đ, cho vay 2.000.000đ thì thẻ chi tiêu hiển thị 300.000đ. Kiểm thử ngày cuối tháng và tháng 2. |
| Home trừ mọi chi tiêu khỏi tổng hạn mức. `monthly_summary_card.dart` trong Budget cộng số chi theo từng budget. | Tách “Spent this month” và “Budget remaining”. Chỉ trừ chi thuộc danh mục có ngân sách, cùng quy tắc cha/con. Phân biệt giao dịch tương lai trong tháng với tiền đã chi tới hôm nay. | Hạn mức ăn 2 triệu, chi ăn 300 nghìn, đi lại ngoài ngân sách 200 nghìn thì tổng chi 500 nghìn và còn 1,7 triệu. Khoản ngoài hạn mức vẫn hiện trong tổng chi. |
| `transactions_tab_content.dart` nhóm theo transactionDate, `transaction_item_card.dart` lại in updatedAt. Tách hay sửa giao dịch cũ làm hai ngày khác nhau. | Dòng giao dịch dùng giờ phát sinh. Ngày nằm ở tiêu đề nhóm. Chỉ đưa “Last edited” vào chi tiết nếu cần. | Sửa hôm nay một giao dịch tuần trước, giao dịch vẫn đúng nhóm và giờ ban đầu. |
| `main_scaffold.dart` tạo mới TransactionsPage sau khi lưu qua nút +. | Giữ màn hình, kỳ, vị trí cuộn và bộ lọc. Nếu khoản mới nằm ngoài bộ lọc, hiện “Saved · View” để mở chi tiết. | Lọc ví A, thêm chi ví B, quay lại vẫn lọc A. Có thể mở khoản vừa lưu mà không xóa lọc. |
| `transaction_summary_card.dart` đặt số dư hiện tại của tối đa hai ví cạnh thu chi theo kỳ. | Chỉ giữ thu, chi, chênh lệch theo kỳ. Đưa số dư hiện tại về Wallets. Khi chỉ lọc khoản vay, thay tổng thu chi 0 bằng số giao dịch và tổng theo từng loại vay. | Xem tháng trước không hiểu nhầm số dư hôm nay là số dư cuối tháng. Debt và Loan không cộng vào thu chi. |
| `wallet_history_page.dart` và `category_history_page.dart` chứa dữ liệu mẫu. Có route walletHistory, chưa thấy lời gọi từ luồng chính. | Kiểm tra khả năng truy cập trước release. Không mở đường dẫn tới dữ liệu mẫu. | Không có luồng người dùng nào hiển thị dữ liệu tài chính giả. |

Hai thay đổi đầu là quyết định về định nghĩa số liệu, cần kiểm tra riêng với dữ liệu mẫu trước khi triển khai. Không sửa chứng từ, số dư hay lịch sử để làm cho hai chỉ số khớp nhau.

## 3. Bố cục đề xuất

Minh họa bằng dữ liệu giả, theo thứ tự từ trên xuống của màn hình điện thoại.

### Home

```text
This month                         Jun 2026
Spent through 18 Jun
4.250.000 đ
↓ 350.000 đ vs same period last month

Budget remaining                 2.100.000 đ  ›
━━━━━━━━━━━━━━━━━━━━────────────
3.900.000 đ of 6.000.000 đ used

Spending                              See all
Food                             2.500.000 đ
Rent                             1.400.000 đ
Transport                          350.000 đ

Monthly trends                              ›
```

Giữ một số tiền nổi bật. Chạm Budget remaining để mở Budget đúng kỳ. Khi chưa đặt hạn mức, thay thanh tiến độ bằng Plan budget. Chạm See all để xem phân bổ đầy đủ và truy cập giao dịch theo danh mục. Monthly trends mở biểu đồ đã có với Overview và By category, giữ chọn 6M/12M và tháng kết thúc. Khi quay lại, giữ lựa chọn và vị trí cuộn. Không cần dựng đồng thời cả ba biểu đồ khi mở Home.

### Transactions

```text
‹               Jun 2026               ›   ☷
Expense · Cash                        Clear
Income          Expense                Net
0 đ             350.000 đ       −350.000 đ

18 Jun                           −350.000 đ
Lunch                             −50.000 đ
Cash · 12:30

Groceries                        −300.000 đ
Cash · 18:15 · Weekly shopping
```

Dùng hàng phẳng có vạch phân cách mảnh. Không lặp ngày hoặc mũi tên ở mỗi hàng. Nếu tên dài, xuống dòng phần tên trước khi co số tiền. Bỏ dòng ghi chú rỗng. Khi lọc khoảng ngày, tiêu đề đổi thành khoảng ngày và ẩn hai mũi tên chuyển tháng. Giữ thao tác vuốt, chọn tháng trực tiếp, Future và xóa lọc. Cần thử nghiệm trước khi thay dải tab tháng hiện tại.

### Add / Edit

```text
Cancel             Expense               Save

                               150.000 đ
Category                       Food › Lunch
Wallet                                 Cash
Date                                  Today
Note                               Optional
```

Bộ chọn loại ở đầu mở đủ Expense, Income, Debt, Loan. Giữ yêu cầu chọn ví và danh mục hợp lệ, không ngầm chọn ví. Mở bàn phím số khi nhập tiền. Save cố định, một vị trí duy nhất. Hiển thị lỗi cạnh trường cần sửa, giữ dữ liệu đã nhập. Thử nghiệm với người thường nhập liên tục trước khi ẩn các nút chọn loại trực tiếp.

## 4. Kế hoạch cho các luồng còn lại

| Khu vực | Thay đổi | Cần bảo toàn |
|---|---|---|
| Lọc và danh sách theo danh mục/ngân sách | Dùng chung hàng giao dịch. Bộ lọc hiện tóm tắt khi đang bật. Đưa Apply vào chân bảng cố định. Thêm tìm kiếm khi danh mục dài. | Loại kết hợp OR, tiêu chí khác kết hợp AND. Phân biệt không có dữ liệu với không có kết quả. |
| Chi tiết giao dịch và Split | Thay vùng icon lớn bằng số tiền, loại và thông tin ví. Sửa, Tách có nhãn riêng. Xóa vào menu phụ. Mỗi phần tách có số tiền và danh mục, ghi chú có thể thu gọn. | Hiện ghi chú đã có, tổng gốc, còn lại hoặc vượt bao nhiêu, chia đều và xác nhận. Không giấu lý do vô hiệu hóa lưu. |
| Budget | Đặt kỳ và nút thêm trên một hàng. Mỗi danh mục ưu tiên số còn lại hoặc số vượt, một thanh tiến độ và đã chi/hạn mức. | Tháng trống ưu tiên Copy from… nếu có nguồn, nếu không dùng Create budget. Tháng đã có dữ liệu vẫn cho sao chép bổ sung từ menu. |
| Lập kế hoạch, thêm, sửa và chi tiết ngân sách | Giữ tổng đã chọn và nút lưu ở đáy. Tên danh mục, đã chi tháng nguồn và ô hạn mức nằm cùng nhóm. Gom các mục bị trùng vào phần mở rộng có lý do. | Không mất chỉnh sửa khi đổi nguồn mà chưa xác nhận. Phân biệt tháng nguồn và tháng đích. Giữ lịch sử và đường dẫn xem giao dịch. |
| Manage | Danh sách đơn sắc gồm Wallets, Debts and loans, Categories. Tách Backup & Restore bằng tiêu đề Data. | Mỗi mục vẫn mở trực tiếp. Giữ mô tả nếu có hậu quả khó đảo ngược. |
| Ví, chỉnh ví và chuyển tiền | Thay nền gradient bằng nền trung tính. Tên và số dư rõ. Tách nhóm ví lưu trữ. Chuyển tiền hiển thị nguồn → đích, số tiền và số dư dự kiến. | Ghi rõ tổng có gồm ví lưu trữ. Phân biệt điều chỉnh số dư với thu chi. Giữ lý do chặn xóa, cảnh báo số dư và xác nhận. |
| Công nợ và hoàn trả | Nổi bật số còn phải trả hoặc thu, dùng chữ phân biệt chiều. Gốc và lịch sử mở rộng khi cần. | Hiện ví thanh toán, ngày, cảnh báo bản ghi thiếu và tác động của xóa lên các ví. |
| Danh mục và biểu mẫu | Phân cấp bằng thụt lề, icon nhỏ và tên. Tái sử dụng bộ chọn phân cấp. | Phân biệt danh mục trùng tên, giữ đủ bốn loại. Báo trước ảnh hưởng tới giao dịch và ngân sách khi xóa. |
| Sao lưu và phục hồi | Hiện lần sao lưu gần nhất, một nút Save backup, hành động Share và Restore riêng. Dùng cùng mẫu hộp thoại cho hành động nguy hiểm. | Giữ cảnh báo file không mã hóa, mục bị bỏ qua, đối chiếu dữ liệu cũ/mới, bản phục hồi và xác nhận Replace all. |
| Trạng thái toàn app | Một mẫu tải, trống, lỗi và thử lại. Thông báo thành công ngắn. Lỗi cần hành động tồn tại tới khi xử lý. | Không thay lỗi tải bằng số 0. Dùng cả chữ và biểu tượng cho vượt hạn mức, lỗi và chiều tiền. |

## 5. Hệ thống giao diện tối giản

Đo trong 102 tệp Dart thuộc các thư mục presentation tại commit trên. Có 21 chỗ khai báo BoxShadow, 9 LinearGradient, 12 giá trị bo góc nguyên khác nhau và 38 khai báo cỡ chữ 10 hoặc 11. Đây là thống kê mã nguồn, không phải số thành phần cùng xuất hiện trên màn hình.

| Thành phần | Quy ước thử nghiệm |
|---|---|
| Nền và chữ | Nền #FFFFFF, bề mặt phụ #F6F7F9, chữ #18212F, chữ phụ #526174, đường phân cách #E3E7ED |
| Màu nhấn | Xanh #2159B5 cho thao tác và lựa chọn. Đỏ #B42318 cho lỗi, vượt hạn mức, xóa. Màu phụ dùng để phân biệt chuỗi biểu đồ. Dấu +/− và nhãn luôn rõ. |
| Chữ | Font hệ thống. Số chính 28–32sp, tiêu đề 18–20sp, nội dung 15–16sp, chú thích 12–13sp. Dùng chữ số đều chiều rộng khi có hỗ trợ. |
| Khoảng cách | Lề 16dp, 8dp trong nhóm, 16–24dp giữa nhóm. Bo 12dp cho bề mặt cần tách. Không đổ bóng từng dòng. |
| Thao tác | Vùng chạm tối thiểu 48×48dp, có nhãn đọc màn hình. Giữ nút + tạo giao dịch, nút thêm ngân sách phải ghi rõ mục đích. |
| Tiền và ngày | Dùng chung formatter. Ví dụ 1.250.000 đ, −50.000 đ. Chỉ rút gọn trên biểu đồ, có cách xem số đầy đủ. |

Bắt đầu ở `lib/core/theme/app_theme.dart`, `lib/core/widgets` và `lib/main_scaffold.dart`. Ưu tiên ThemeData, ColorScheme, TextTheme và các widget đang dùng. Không thêm thư viện UI. Chưa bật dark mode trong đợt này vì nhiều màu vẫn khai báo trực tiếp.

## 6. Trình tự triển khai

| Đợt | Phạm vi | Điều kiện chuyển tiếp |
|---|---|---|
| 14.0 · P0 | Chụp giao diện gốc với dữ liệu giả. Chốt định nghĩa chi tiêu, kỳ, số dư. Kiểm tra route mẫu và giữ bộ lọc sau khi lưu. | Kiểm thử các ví dụ mục 2. Lưu ảnh trước thay đổi để so sánh. |
| 14.1 · P0 | Theme cơ bản, màu sắc, kiểu chữ, khoảng cách. | Dùng chung quy tắc hiển thị số tiền và màu thu chi. |
| 14.2 · P0 | Hàng giao dịch, tiêu đề kỳ, tổng thu chi, bộ lọc, thêm và sửa giao dịch. | Thêm khoản chi từ tab bất kỳ bằng một lần chạm để mở form. Lưu được khi mở bàn phím. Xem chi tiết và quay lại không mất lọc. |
| 14.3 · P1 | Home, biểu đồ và Budget, gồm bản nháp tháng và Split. | Xem số đã chi và còn lại trên màn hình đầu 390×844 ở tỷ lệ chữ mặc định. Sao chép nguyên tháng trong hai lần nhấn. Tách không đổi số dư. |
| 14.4 · P1 | Manage, ví, chuyển tiền, danh mục, công nợ, sao lưu. | Kiểm thử thao tác nguy hiểm, hủy, dữ liệu thiếu và lỗi nhập. Không mất cảnh báo. |
| 14.5 · P2 | Rà soát toàn app, TalkBack, chữ lớn, hiệu năng, loại bỏ style trùng sau khi chuyển đổi. | Không tràn bố cục, số tiền bị cắt hoặc hành động không thể tiếp cận trong ma trận bên dưới. |

### Ma trận kiểm tra đề xuất

- Điện thoại 320×640, 390×844, 412×915. Tỷ lệ chữ 100%, 130%, 200%. Kiểm tra bàn phím, cuộn và nút Back.
- Dữ liệu trống, 1 giao dịch, nhiều năm lịch sử, ví lưu trữ, ngân sách vượt mức, ngày cuối tháng, tên dài, số âm và 12.345.678.901 đ.
- Tương phản chữ thường tối thiểu 4,5:1. Kiểm tra dấu tiền và mô tả biểu đồ khi không phân biệt màu. TalkBack đọc được số tiền, ngày và ví.
- So sánh trước/sau với cùng dữ liệu cho bốn việc gồm ghi một khoản chi, tìm giao dịch theo ví, sao chép tháng và đối chiếu ngân sách. Đếm lần chạm, thao tác quay lại và lỗi. Chưa có số đo thực tế.
- Kiểm thử widget và ảnh chụp giao diện cho trạng thái chính. Chạy lại các bộ test giao dịch, bộ lọc, chia giao dịch, biểu đồ, ngân sách, ví, nợ và sao lưu khi thay đổi phần liên quan.
