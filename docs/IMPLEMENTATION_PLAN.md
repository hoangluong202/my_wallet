# Kế hoạch chuẩn bị triển khai — My Wallet

**Trạng thái hiện tại** — Đang ở pha 7. Form nhập nhanh đã sẵn sàng để dùng thử. Quyết định điền sẵn ví và danh mục còn chờ phản hồi thực tế. Xem mục 12.
**Ngày rà soát** — 2026-12-30.
**Căn cứ:** `AGENTS.md`, `docs/PROJECT_CONTEXT.md`, `docs/BUSINESS_RULES.md`, `docs/GAP_ANALYSIS.md`, mã nguồn và test hiện có.
**Ranh giới phân tích ban đầu:** chỉ rà soát tài liệu/source. Phạm vi sau đó được mở sang implementation trong phiên hiện tại.

> **Cập nhật triển khai 2026-12-21:** App vào thẳng main shell; wallet archive/balance adjustment, debt/loan repayments và recurring budget revisions đã có data/repository flows và tests. Lịch sử điều chỉnh số dư lưu và hiển thị ghi chú tùy chọn. Xem trạng thái chi tiết ở cuối tài liệu.

## 1. Mục tiêu chuẩn bị

Đưa ứng dụng hiện tại gần hơn với các quy tắc đã xác nhận cho thử nghiệm cá nhân: ghi chép tài chính offline, số dư chính xác, khoản vay/cho vay được phân biệt với thu/chi, ngân sách theo tháng có lịch sử, và báo cáo không cộng trùng. Bảo toàn dữ liệu SQLite hiện hữu là yêu cầu xuyên suốt.

## 2. Hiện trạng và ranh giới sản phẩm

### Đã có trong source

- Flutter/Dart với `ChangeNotifier` ViewModel, GetIt DI và Drift/SQLite.
- Màn hình ví, giao dịch, danh mục, ngân sách và dashboard.
- Các transaction type `income`, `expense`, `debt`, `loan`; transfer cập nhật số dư hai ví và không ghi transaction.
- Migration Drift tuần tự đến schema version 10.
- Firebase khởi tạo ở `main.dart` và luồng Google sign-in có trong source.

### Mục tiêu đã xác nhận

- Một người dùng thử nghiệm; không yêu cầu sign-in/profile.
- Local/offline; hỗ trợ backup/restore thủ công từ Phase 9, chưa yêu cầu cloud sync.
- Ví mới có balance 0; balance được phép âm; ví ngừng dùng được archive và vẫn xem lịch sử.
- Transaction income/expense/debt/loan có semantics riêng; mỗi khoản vay/cho vay theo dõi gốc và lần trả/thu hồi.
- Category cây tối đa một cấp, transaction có thể gắn trực tiếp vào cha hoặc con.
- Mỗi ngân sách thuộc một tháng và năm. Các tháng khác nhau có thể dùng cùng một danh mục.
- Dashboard thu/chi và category roll-up phải tránh tính trùng.

## 3. Nguyên tắc triển khai

1. Giữ feature structure, repository contracts, ViewModel và DI hiện hữu; chỉ thêm/đổi tầng nếu một use case cụ thể cần.
2. Mọi phép ghi nhiều bảng (transaction và balance, transfer, archive/delete, debt repayment) phải atomic bằng Drift transaction.
3. Không tự suy diễn rằng transaction `debt`/`loan` cũ đại diện cho một khoản vay cụ thể; cần giữ lịch sử và thiết kế cách xử lý tương thích trước migration.
4. Thay đổi schema phải có migration từ các version cần hỗ trợ, giữ dữ liệu và test migration. Không xóa local data khi bỏ auth.
5. Số tiền là integer VND, không dùng floating point cho tính toán tài chính.
6. Phạm vi pha 0–8 chưa bao gồm backup. Phase 9 bổ sung sao lưu thủ công.

## 4. Trình tự đề xuất và đầu ra

| Pha | Nội dung | Đầu ra review được | Điều kiện hoàn tất |
|---|---|---|---|
| 0. Baseline integrity | Thiết lập test coverage cho transaction create/update/delete, transfer, FK/delete behavior và migration hiện tại; xác định test DB patterns. | Baseline test matrix và kết quả hiện trạng | Có thể chứng minh balance cũ được hoàn tác/áp dụng đúng; lỗi giữa chuỗi ghi không để dữ liệu nửa vời; các điểm chưa xác minh được ghi rõ. |
| 1. Local access/offline | Cho vào nghiệp vụ mà không cần Google sign-in/profile; rà startup dependency Firebase và giữ dữ liệu SQLite qua restart. | Luồng khởi động signed-out/offline và regression tests | Cold start offline tới được màn hình nghiệp vụ; dữ liệu cục bộ còn nguyên; không có thao tác xóa khi sign-out/account change. |
| 2. Wallet lifecycle | Ví tạo mới bắt đầu 0; archive/unarchive; archived ẩn khỏi picker giao dịch mới nhưng history vẫn xem được; hard-delete chỉ archived và không có transaction. Cho phép balance âm. | Wallet rules, migration, repository/UI và test | Tất cả đường tạo/chỉnh balance tuân rule; archive không làm mất history; xóa sai điều kiện bị từ chối rõ ràng. |
| 3. Financial ledger semantics | Thiết kế obligation/repayment cho vay và cho mượn; thao tác gốc và repayment cập nhật balance atomically; sửa/xóa repayment tính lại outstanding; tách khỏi income/expense. | Data model/migration, luồng ghi và test nghiệp vụ | Trả một phần/nhiều lần đúng; sửa/xóa trả cập nhật số còn lại; các khoản này không lọt vào thu/chi/budget. |
| 4. Adjustment history | Ghi điều chỉnh có dấu vết và ảnh hưởng balance, loại khỏi thu/chi/budget. | Record/UI tối thiểu, migration và aggregation tests | Có thể tra cứu adjustment theo ví/thời gian; tăng/giảm balance đúng; không bị coi là income/expense. |
| 5. Category và báo cáo | Cho chọn category cha; bảo vệ type khi category đã dùng; roll-up/drill-down phân biệt direct-on-parent và children, không double count. | Picker, aggregation contract, test cases | Chọn cha/con được; cha tổng hợp direct + children; chart tổng quan không đồng thời cộng cha và con như hai khoản độc lập. |
| 6. Monthly budgets | Lọc ngân sách theo tháng và năm. Kiểm tra trùng lặp trong cùng kỳ. | Budget period model/migration, repository/UI và tests | Sửa một kỳ giữ nguyên các kỳ khác. Chỉ tính expense hợp lệ và cho phép lưu giao dịch vượt mức. |
| 7. Quick entry trial | Đánh giá form một màn hình bằng sử dụng thực tế; chỉ sau đó quyết định default category/wallet theo hành vi. | Ghi nhận quan sát và quyết định cập nhật BR nếu cần | Không tự đặt default “gần dùng nhất” khi chưa có feedback; amount/type vẫn là thao tác ưu tiên. |

Pha 0 nên đi trước các thay đổi ledger và schema vì balance hiện được lưu trên wallet đồng thời chịu ảnh hưởng bởi giao dịch. Pha 3/4 cần được chốt model trước khi thay aggregation. Các pha có migration nên được triển khai thành lát cắt nhỏ, không dồn nhiều thay đổi độc lập vào một migration khó kiểm tra.

## 5. Phân rã use case để code sau khi review

### Wallet

- Create wallet: name/icon theo pattern hiện tại, balance cố định bằng 0.
- Archive/unarchive: giữ record và lịch sử; loại archived khỏi các luồng tạo transaction/transfer mới.
- Permanent delete: chỉ khi archived và không có transaction; repository kiểm tra điều kiện trong transaction DB.
- Balance adjustment: thêm record riêng; amount/direction, timestamp và note cần thiết kế trước khi code.

### Transactions, debts and loans

- Existing income/expense: giữ category, wallet, amount, date, optional note và cập nhật balance.
- New borrowing/lending: tạo một obligation cụ thể và dòng tiền gốc gắn với ví; không làm đổi income/expense.
- Repayment/collection: gắn obligation, cập nhật balance và outstanding; giới hạn tổng trả/thu hồi theo số còn lại cần được quyết định rõ (khuyến nghị chặn vượt số còn lại, nhưng cần chốt trước implementation).
- Edit/delete: reversal + reapply trong một database transaction; mọi repayment phải giữ tham chiếu obligation hợp lệ.
- Legacy `debt`/`loan`: giữ nguyên record và balance hiện tại; không tự gắn vào obligation mới. Cần quyết định hiển thị/biên tập legacy records sau khi model mới ra đời.

### Categories, budgets and dashboard

- Category cha/con cùng type; category đã dùng không được đổi type; xóa category đã dùng cần chuyển transaction cùng type theo rule; xóa category xóa budget liên quan theo quyết định đã chốt.
- Parent budget spending = transaction gắn trực tiếp parent + expense thuộc children. Child budget cùng tháng không thể tồn tại đồng thời với parent budget.
- Dashboard month totals chỉ tổng hợp income/expense thật; category overview roll-up không cộng cha và con hai lần; drill-down cho thấy khoản trực tiếp cha và các con.
- Period definition: tháng dương lịch, boundary theo local date; các truy vấn tháng cần cùng một quy ước inclusive/exclusive để tránh lệch ngày cuối tháng.

## 6. Thiết kế dữ liệu cần review trước khi code

Không chốt schema cụ thể trong tài liệu này. Trước migration cần lập ERD/decision record cho các mục sau:

- Wallet archived state (và liệu có cần archived timestamp hay chỉ boolean).
- Adjustment record: wallet, signed amount/direction, thời điểm, optional note; cách tính balance cũ và mới.
- Obligation: loại borrowing/lending, principal, ngày, wallet và outstanding derivation; repayment/collection references và lifecycle.
- Budget version/effective month: cách lưu mức lịch sử mà không nhân bản mơ hồ theo ngày.
- Foreign key, index, uniqueness và delete policies cho từng liên kết.
- Version upgrade path bắt đầu từ schema version nào còn hỗ trợ; dữ liệu seed/default category có cần cập nhật không.

Không dùng cùng một `transaction` type cho adjustment/transfer/repayment nếu điều đó làm sai report semantics hoặc khiến dữ liệu cũ không phân biệt được. Tên bảng/kiểu cuối cùng thuộc bước design chi tiết.

## 7. Quyết định cần chốt trong design trước khi code liên quan

Đây là các câu hỏi triển khai còn lại, không phủ định business rules đã xác nhận:

1. **Repayment vượt outstanding:** từ chối, cho phép balance âm ở obligation, hay tạo phần dư thành giao dịch khác? Khuyến nghị từ chối và hiển thị số còn lại trước khi lưu.
2. **Legacy debt/loan:** sau khi thêm obligation, legacy records chỉ đọc/lưu như lịch sử cũ hay có thao tác migrate thủ công? Không tự map từ category.
3. **Adjustment amount:** người dùng nhập balance thực tế để app suy ra chênh lệch, hay nhập trực tiếp khoản chênh lệch? Hai cách có khác biệt UX và audit.
4. **Unarchive:** có luôn cho phép unarchive hay chỉ khi ví chưa bị xóa; đảm bảo không đổi liên kết lịch sử.
5. **Budget history** đã chốt theo BR-BUDGET-001. Mức sửa áp dụng cho toàn bộ tháng của ngân sách đang mở.
6. **Schema support:** xác định minimum database version phải nâng cấp và có cần hỗ trợ downgrade hay không (khuyến nghị không downgrade data schema; cần backup strategy mới nếu sau này yêu cầu).

Mục 1–5 cần product/design decision trước khi code các use case tương ứng; có thể chuẩn bị baseline tests và thiết kế migration độc lập trong khi chờ.

## 8. Acceptance checklist tổng thể

- [ ] Tài liệu thiết kế dữ liệu và migration được review trước khi sửa schema.
- [ ] Người dùng vào và dùng nghiệp vụ offline không cần sign-in; data hiện có không bị xóa.
- [ ] Tất cả balance updates đúng, atomic, và hỗ trợ giá trị âm.
- [ ] Archive giữ lịch sử; hard-delete obey điều kiện đã chốt.
- [ ] Debt/loan/repayment và adjustment không làm sai income, expense, budget hoặc dashboard.
- [x] Biểu đồ và ngân sách cha tính mỗi giao dịch trực tiếp hoặc thuộc danh mục con một lần.
- [x] Ngân sách tháng giữ lịch sử và cho phép lưu giao dịch vượt mức.
- [ ] Migration tests chứng minh dữ liệu hiện có được bảo toàn qua các version còn hỗ trợ.
- [ ] Tests bao phủ repository/use-case logic, widget behavior trọng yếu và migration; validation commands được chọn theo từng PR/lát cắt.
- [ ] Tài liệu BR/GAP được cập nhật cùng thay đổi, xóa trạng thái Open/Unverified khi đã có bằng chứng.

## 9. Rủi ro và cách giảm thiểu

| Rủi ro | Tác động | Cách giảm thiểu trước/ trong implementation |
|---|---|---|
| Balance cache lệch với transaction history | Sai tổng tài sản | Baseline test; mọi reversal/reapply và transfer trong DB transaction; cân nhắc reconciliation test. |
| Migration làm mất dữ liệu local | Mất lịch sử tài chính | Fixture database cũ; upgrade test; schema changes nhỏ, có backfill rõ ràng. |
| Legacy debt/loan không có obligation ID | Không tính được outstanding lịch sử | Không tự suy diễn; giữ nguyên và xác định UX legacy trước khi sửa report. |
| Report thay đổi khi phân loại lại debt/loan | Totals lịch sử khác trước | Chốt semantics và regression fixtures; ghi rõ đây là sửa cách tính theo rule đã xác nhận. |
| Auth removal đụng startup/Firebase DI | App không khởi động hoặc data lifecycle đổi ngoài ý muốn | Rà call sites trước khi xóa; giữ DI thay đổi tối thiểu; test cold start/offline và dữ liệu. |
| Ngân sách xuất hiện ở sai tháng | Tổng hạn mức bị cộng thừa | Kiểm thử chuyển tháng, đổi năm, kỳ trống và sửa dữ liệu cũ. |

## 10. Tiêu chí chuyển từ tài liệu sang code

Có thể bắt đầu code sau khi người review đồng ý thứ tự pha và phạm vi, đồng thời các quyết định phụ thuộc trực tiếp được chốt. Mốc đầu tiên nên là Pha 0: thêm/hoàn thiện regression tests và xác nhận baseline. Không cần chốt trước toàn bộ UX quick-entry vì pha đó được đánh giá sau trial; không được dùng điều này để trì hoãn các quyết định dữ liệu/migration cần thiết.

## 11. Trạng thái sau lát cắt triển khai đầu tiên

### Đã làm

- Startup không khởi tạo Firebase; `MyApp` mở main route trực tiếp và auth không còn được đăng ký trong GetIt.
- Drift schema v14: `wallets.isArchived`, bảng `balance_adjustments`, debt/repayment tables và `budget_revisions`; migration nâng từ schema v10 qua v11–v14.
- Ví mới có balance 0; form chỉnh balance cho phép số âm; thay đổi balance qua repository được lưu thành adjustment delta atomically.
- Archive/restore wallet; archived wallet bị lọc khỏi quick-entry/transfer; hard-delete kiểm tra archived, không có transaction và không có adjustment history.
- Transaction create/update/delete gom phép tính balance dùng helper, không còn `print`; debt/loan bị loại khỏi income/expense/day/category totals.
- Transfer từ chối amount không dương, cùng source/target và archived wallets; các balance updates vẫn nằm trong Drift transaction.
- Mỗi debt/loan transaction mới tạo obligation riêng; repayment/collection là record riêng, chặn trả quá principal còn lại; sửa/xóa repayment đảo và áp dụng wallet effect atomically.
- Ngân sách lưu mức và danh mục theo từng tháng. Các thay đổi ở tháng này giữ nguyên số liệu tháng khác.
- Chọn category cha có con; chặn đổi type category đã có transaction; budget chỉ nhận expense category và chặn budget cha/con cùng tháng.
- Dashboard roll-up expense category con lên parent và drill-down qua category tree.
- Wallet detail hiển thị balance adjustment history theo thời gian.
- Sửa foreign-key constraint category parent để dùng tên column SQLite `parent_category_id`.
- Thêm tests repository in-memory cho balance create/update/delete, số dư âm, report debt/loan, wallet archive/transfer và adjustment.

### Còn lại trước khi xem toàn bộ plan hoàn tất

- Debt/loan principal transaction mới tạo obligation; các debt/loan transactions cũ vẫn không tự được backfill. Chưa có form tạo/sửa obligation độc lập; principal được mở từ transaction form hiện tại.
- Dashboard category chart tổng hợp child vào parent; khi mở danh sách, giao dịch trực tiếp trên parent được tách khỏi từng nhóm child.
- Adjustment history lưu và hiển thị ghi chú tùy chọn; repository test xác nhận ghi chú được lưu và đọc lại.
- Migration test kiểm tra upgrade schema v10 qua v14, giữ wallet/transaction và seed budget revision cho dữ liệu cũ; test 13→14 cũng được giữ.
- Widget test xác nhận auth-free cold start tới main shell và startup skeleton không tràn ở viewport điện thoại; kiểm thử chọn ví đã lưu trữ được bổ sung ở pha 7.
- Quick-entry defaults vẫn chờ trial thực tế; không tự chọn ví/category mặc định trước khi có feedback.

### Validation của lần triển khai đầu tiên

- `flutter analyze`: không có lỗi compile; còn lint/info warnings chủ yếu là các vấn đề đã có trong source (deprecated `withOpacity`, style và override).
- `flutter test`: toàn bộ tests hiện có và tests mới passed với `LD_LIBRARY_PATH` trỏ tới SQLite library của môi trường.
- Codegen Drift chạy sau thay đổi schema.

## 12. Tiến độ ngày 2026-12-30

### Rà soát các pha trước

- Pha 0–5 đã có các luồng chính và kiểm thử hồi quy. Các ô chưa đánh dấu ở mục 8 vẫn cần bằng chứng riêng, đặc biệt là khởi động lại trên thiết bị với dữ liệu có sẵn.
- Phản hồi dùng thử cho thấy `685161a` đã đưa ngân sách cũ sang các tháng sau. Khôi phục điều kiện của `b1a68af` trên `main` theo BR-BUDGET-001. Lọc cả ngày bắt đầu và kết thúc trước khi đọc phiên bản trong tháng. Giữ nguyên schema v14 và các phiên bản đã lưu.
- Danh sách và chi tiết dùng cùng tháng. Khi sửa từ lịch sử, form tải mức đang có hiệu lực. Kiểm thử bao phủ chồng lấn giữa các kỳ, khoản chi cuối tháng, tổng chi cha/con, khoản cho vay và chi vượt mức.

### Pha 7 — Nhập nhanh

Form mở ở loại Expense và tập trung vào số tiền. Ví và danh mục để trống. Khi đổi loại, form bỏ danh mục không phù hợp và giữ các trường còn lại. Nếu chưa có lựa chọn, có thể tạo ví hoặc danh mục rồi tiếp tục bản nháp. Ví đã lưu trữ không xuất hiện trong danh sách chọn.

**Kết quả kỹ thuật** — 27/27 kiểm thử đạt với Flutter 3.35.7 và SQLite cục bộ. `flutter analyze --no-pub --no-fatal-infos` còn 44 thông tin lint, không có lỗi hay cảnh báo. Các kiểm thử mới nằm ở [form giao dịch](../test/add_transaction_page_test.dart), [form ngân sách](../test/budget_form_test.dart) và [lịch sử ngân sách](../test/budget_repository_history_test.dart).

### Dùng thử cá nhân

Ghi nhận khi có giao dịch thật. Chỉ cần mô tả thao tác và điểm vướng, không cần ghi số tiền, tên ví hay nội dung giao dịch.

| Tình huống | Điều cần quan sát | Phản hồi thực tế |
|---|---|---|
| Nhập nhiều khoản chi liên tiếp | Ví hoặc danh mục nào phải chọn lại nhiều lần? | Chưa có |
| Đổi từ chi sang thu hoặc vay | Có nhận ra cần chọn lại danh mục và giữ được các trường khác không? | Chưa có |
| Chọn ví khác, nhập ngày cũ hoặc thêm ghi chú | Bàn phím hay số lần cuộn có gây chậm không? | Chưa có |

**Điều kiện kết thúc pha 7** — Đối chiếu phản hồi với rủi ro ghi nhầm, quyết định riêng cho ví và danh mục rồi cập nhật BR-TRANSACTION-001 nếu thay đổi. Chưa áp dụng quy tắc chọn mục đầu tiên hoặc gần dùng nhất.

## 13. Phản hồi từ thiết bị — Debts and loans

- Đã tái hiện `Bad state: Principal transaction not found` trên SQLite v14 khi một hồ sơ thiếu giao dịch gốc. Truy vấn cũ cũng có thể trả về cùng lỗi khi thiếu ví hoặc danh mục. Chưa xác định nguyên nhân cụ thể trên thiết bị.
- Khi vào Debts and loans, ứng dụng dọn hồ sơ thiếu giao dịch gốc và không có lần thanh toán nào. Với hồ sơ thiếu giao dịch gốc nhưng còn lịch sử thanh toán, nút `Delete record` yêu cầu xác nhận trước khi xóa cả hai trong cùng giao dịch SQLite. Việc dọn hồ sơ giữ nguyên số dư và bỏ qua các khoản chỉ thiếu ví hoặc danh mục. Khi xóa giao dịch gốc chưa có lần hoàn trả, ứng dụng xóa hồ sơ liên quan trong cùng giao dịch SQLite kể cả khi cơ chế xóa tự động bị tắt.
- [Kiểm thử hồi quy](../test/debt_integrity_test.dart) gồm nâng cấp v13 lên v14, kiểm tra số dư và lịch sử, thay đổi số còn lại khi trả nợ, xóa giao dịch gốc và hiển thị đồng thời khoản có lỗi cùng khoản hợp lệ. Không đổi schema.

### Thanh toán và thu hồi

- Tái hiện lỗi `TextEditingController was used after being disposed` khi lưu tiền trong lúc bàn phím đang mở. Thao tác ghi có thể đã hoàn tất trước khi giao diện báo lỗi. Kiểm tra lịch sử trước khi nhập lại.
- Hộp thoại thêm và sửa dùng chung ô nhập do Flutter quản lý. Khi lưu, nút bị khóa để tránh ghi trùng. Lỗi ghi được hiển thị trong hộp thoại, giữ nguyên số tiền để thử lại.
- Kiểm thử cả hai chiều tiền, chạm lưu hai lần, hủy sửa, nhập quá số còn lại, thử lại sau lỗi và hoàn tác nếu xóa lịch sử thất bại.

### Xóa khoản vay và đối chiếu số dư

- Nút xóa trên từng khoản yêu cầu xác nhận trước khi xóa cả giao dịch gốc và lịch sử. Mỗi ví được hoàn tác theo tổng biến động của chính ví đó, kể cả khi đã đổi ví của giao dịch gốc hoặc đã tất toán. Khi còn lịch sử, thao tác xóa trực tiếp ở Transactions hướng người dùng về Debts and loans.
- Lịch sử hiển thị ví, thời gian, số tiền và ghi chú, sắp theo lần thanh toán mới nhất. Ví còn lịch sử thanh toán không thể bị xóa vĩnh viễn.
- Bổ sung kiểm thử sửa và xóa từng lần, chuyển ví, số dư ví đã lưu trữ, lỗi khi xóa giao dịch gốc và tổng thu chi. Không thay đổi schema.

## 14. Phase 8 — Ổn định và kiểm thử hồi quy

Đối chiếu với BUSINESS_RULES.md và các rủi ro trong GAP_ANALYSIS.md. Các mô tả hiện trạng trong hai tài liệu đó phản ánh thời điểm khảo sát ban đầu.

| Phạm vi | Tiêu chí kiểm tra | Test trong thư mục test/ |
|---|---|---|
| Ví và chuyển tiền | Ví mới luôn bắt đầu từ 0. Chuyển sang ví đã lưu trữ bị từ chối. Sau khôi phục, chuyển tiền có thể làm số dư âm. Điều chỉnh lưu chênh lệch và ghi chú. | wallet_repository_lifecycle_test.dart |
| Nhập và sửa giao dịch | Ẩn ví đã lưu trữ, cho phép giữ ví gốc khi sửa. Đổi sang loại chưa có danh mục phải xóa lựa chọn cũ. | transaction_entry_test.dart |
| Sổ giao dịch | Từ chối số tiền không dương. Nếu chuyển giao dịch sang ví đã lưu trữ thất bại, cả hai số dư và liên kết ví phải giữ nguyên. Kiểm tra sửa, xóa, hoàn trả và tổng hợp danh mục. | transaction_repository_balance_test.dart |
| Ngân sách và nâng cấp | Ngân sách độc lập từng tháng theo Phase 7, chặn trùng ngân sách cha/con, kiểm tra nâng cấp từ schema 10 và 13 lên 14. | budget_repository_history_test.dart |
| Khởi động | Vào màn hình chính khi chưa đăng nhập, kiểm tra bố cục trên màn hình nhỏ. | app_offline_startup_test.dart |

### Cách chạy lại

Sau khi lấy dependencies, chạy `dart run build_runner build --delete-conflicting-outputs` để sinh các DAO Drift chưa được theo dõi trong Git. Chạy `flutter analyze` và `flutter test`. Trên Linux, bảo đảm sqlite3 có thể nạp libsqlite3.so.

### Cần xác minh trên thiết bị

- Tắt mạng, mở ứng dụng, tạo giao dịch, đóng hẳn và mở lại. Đối chiếu lịch sử, số dư, dashboard và ngân sách với dữ liệu đã nhập.
- Kiểm tra bản nâng cấp trên bản sao dữ liệu thật. Các bài test migration dùng dữ liệu mô phỏng.
- Giữ Quick Entry của Phase 7, không tự chọn ví hoặc danh mục.

## 15. Phase 9 — Backup & Restore

Mở Profile → Backup & Restore. Save backup lưu file qua hộp thoại hệ điều hành. Share backup mở bảng chia sẻ. Chỉ cập nhật thời điểm lưu khi thao tác lưu hoàn tất. Bản dự phòng nằm trong thư mục hỗ trợ ứng dụng, có thể mất khi gỡ ứng dụng.

File MyWallet_yyyy-MM-dd_HHmmss.mywallet dùng JSON UTF-8, format my_wallet_backup, backupVersion 1, databaseVersion 14, VND. Mốc tạo file UTC ISO 8601. Thời gian trong bản ghi là Unix milliseconds. SHA-256 tính trên JSON thu gọn trước khi thêm trường sha256. Checksum giúp phát hiện thay đổi ngoài ý muốn, không xác thực người gửi. Chỉ sử dụng file đáng tin cậy. Phiên bản khác bị từ chối cho đến khi có bộ chuyển đổi.

### Kiểm thử

- Chạy flutter pub get, sinh DAO Drift như Phase 8, chạy flutter analyze và flutter test. test/backup_test.dart kiểm tra tám nhóm dữ liệu, bản dự phòng, hủy, lỗi định dạng, sai quan hệ và rollback khi SQLite lỗi.
- Trên Android/iOS, lưu khi offline, hủy hộp thoại, chia sẻ, chuyển file sang thiết bị khác, kiểm tra preview rồi thay thế trên dữ liệu thử nghiệm. Đối chiếu số dư, tổng thu chi, ngân sách và dư nợ sau khởi động lại. Khôi phục bản dự phòng để đối chiếu dữ liệu trước đó.

## 16. Phase 10 — Trạng thái giao diện và xử lý lỗi

Bắt đầu từ feature/phase-9-backup tại e517334. Giữ nguyên dữ liệu và quy tắc tài chính của Phase 7–9.

- Ví, danh mục và ngân sách trống có nút mở form tạo mới. Danh mục giữ loại đang chọn. Ngân sách giữ tháng đang xem.
- Giao dịch phân biệt tháng trống với thời gian tương lai. Danh sách theo danh mục hoặc ngân sách hiển thị khoảng ngày đã lọc. Vay nợ hướng dẫn cách ghi nhận khoản đầu tiên.
- Dashboard và các danh sách dùng LiveData để phân biệt đang tải, tải thất bại và kết quả hợp lệ. Khi lỗi, người dùng có thể tải lại truy vấn mà không phải mở lại trang. Không đưa lỗi kỹ thuật vào nội dung hiển thị. Khi điều kiện truy vấn đổi, đổi key theo điều kiện đó để lấy dữ liệu mới.
- Kiểm thử tự động trong test/list_feedback_test.dart và test/monthly_spending_comparison_card_test.dart bao gồm thao tác thử lại, chữ lớn trên màn hình thấp, mở form và giữ bộ lọc.
- Kiểm tra thiết bị thật với tài khoản chưa có dữ liệu, sau khi tạo bản ghi đầu tiên và sau khi khôi phục file Phase 9. Đổi tháng, đổi tab và kiểm tra phần nội dung cuối danh sách khi tăng cỡ chữ.
