# Gap Analysis — My Wallet

> Báo cáo khảo sát ban đầu. Từ Phase 9, BR-BACKUP-001 đã được cập nhật để hỗ trợ sao lưu và khôi phục thủ công. Xem BUSINESS_RULES.md.

**Trạng thái:** Bản phân tích để review trước triển khai; cập nhật 2026-12-21, bao gồm các quyết định đã xác nhận ngày 2026-12-18.
**Nguồn:** `AGENTS.md`, `docs/PROJECT_CONTEXT.md`, `docs/BUSINESS_RULES.md`, source ứng dụng, Drift schema/migrations, tests hiện có và cấu hình liên quan.
**Phạm vi:** Chỉ đọc và phân tích. Không sửa application code, database hoặc dependencies; không chạy tests/build. Không đọc file cấu hình Firebase có thể chứa thông tin nhạy cảm.

## Cập nhật sau triển khai ngày 2026-12-30

Các phần đánh số bên dưới là bản phân tích trước triển khai. Xem [tiến độ và kịch bản dùng thử](IMPLEMENTATION_PLAN.md) cho trạng thái hiện tại.

| Mục | Kết quả |
|---|---|
| GAP-TRAN-002 | Đã ưu tiên loại và số tiền, chặn lưu thiếu trường hoặc dùng sai danh mục. Còn chờ trải nghiệm thực tế để quyết định cách điền sẵn. |
| GAP-BUDGET-001 | Đã khôi phục lặp tháng và kiểm tra lịch sử mức, lịch sử danh mục, sửa nhiều lần trong tháng, hiển thị chi tiết theo tháng. |
| GAP-BUDGET-002 | Đã kiểm tra chồng lấn khi tạo và sửa. Tổng chi ngân sách cha chỉ tính expense trực tiếp và thuộc danh mục con. |

## 1. Executive Summary

Sản phẩm thử nghiệm đã xác nhận là nhật ký tài chính cá nhân cho chủ dự án, lưu dữ liệu cục bộ và hoạt động offline. Authentication, cloud sync, backup/restore, export và savings goals chưa thuộc yêu cầu giai đoạn hiện tại; việc chưa có các chức năng này không được xem là gap. Source khởi tạo Firebase và có Google sign-in, trái với phạm vi không yêu cầu đăng nhập.

Các chênh lệch đáng chú ý:

- Form tạo ví yêu cầu số dư ban đầu thay vì bắt đầu từ 0; form sửa số dư cũng từ chối số âm.
- Chưa có trạng thái archive cho ví. Quyết định đã chốt: chỉ xóa vĩnh viễn ví đã archive và không còn transaction liên quan.
- Dashboard đang tính `debt` như income và `loan` như expense. Chưa có bản ghi khoản vay/cho vay riêng hoặc repayment liên kết.
- Category picker không cho gắn transaction trực tiếp vào category cha có category con.
- Budget được lưu theo date range riêng; chưa thấy recurring rule và lịch sử mức theo tháng, trong khi thay đổi phải có hiệu lực ngay trong tháng hiện tại và các tháng sau.
- Transaction create/update/delete cập nhật balance trong Drift transaction, nhưng chưa thấy repository tests bao phủ các phép tính đảo/áp dụng lại và các tình huống lỗi.

Các câu trả lời đã chốt loại bỏ những mục từng còn mở: không cần trường loại ví riêng; category cha/con cùng type; không xóa category cha khi còn con; xóa category đồng thời xóa budget. Cloud sync và backup/restore không phải gap. Danh sách gap dưới đây không xem các tính năng tương lai hoặc chưa được xác nhận là yêu cầu.

## 2. Gap Analysis Matrix

Priority: **P1** ảnh hưởng quy tắc cốt lõi hoặc tính đúng đắn dữ liệu tài chính; **P2** ảnh hưởng năng lực đã xác nhận nhưng có tác động dữ liệu thấp hơn. Complexity là ước lượng sơ bộ, không phải cam kết lịch thực hiện.

| Gap ID | Module / vấn đề | Requirement / BR | AS-IS → TO-BE và khoảng cách | Type | Business / Technical Impact | Priority / Complexity | Dependencies, rủi ro, Acceptance Criteria, xác minh |
|---|---|---|---|---|---|---|---|
| GAP-AUTH-001 | Authentication và user profile | BR-USER-001, BR-DATA-001 | App khởi tạo Firebase, có Google sign-in/profile → vào chức năng tài chính không cần sign-in hoặc hồ sơ. | CONFLICT | Sign-in gây cản trở trial một người dùng; startup Firebase có thể ảnh hưởng truy cập offline. | P1 / M | Phụ thuộc startup, auth routing, profile UI, DI. Rủi ro: thay đổi vòng đời dữ liệu local ngoài ý muốn. AC: mở và dùng nghiệp vụ không cần Google sign-in/profile; dữ liệu local còn sau restart. Verify runtime cold-start và luồng signed-out. Bằng chứng: [main.dart](../lib/main.dart#L10), [auth_repository.dart](../lib/features/auth/data/repositories/auth_repository.dart#L28), [auth_viewmodel.dart](../lib/features/auth/presentation/viewmodels/auth_viewmodel.dart#L26). |
| GAP-WALLET-001 | Số dư ban đầu | BR-WALLET-002 | Form bắt nhập số dư khởi điểm và lưu giá trị → ví mới luôn bắt đầu từ 0, không yêu cầu số dư có trước khi dùng app. | CONFLICT | Balance khởi điểm có thể đưa tài sản trước kỳ ghi chép vào dữ liệu. | P1 / S | Phụ thuộc wallet form/viewmodel. Rủi ro: giữ phân biệt tạo mới và sửa ví. AC: tạo ví không cần nhập balance, DB/UI ghi 0. Verify form và persistence. Bằng chứng: [wallet_form_page.dart](../lib/features/wallets/presentation/form/wallet_form_page.dart#L258), [wallet_form_viewmodel.dart](../lib/features/wallets/presentation/form/wallet_form_viewmodel.dart#L65). |
| GAP-WALLET-002 | Balance âm | BR-WALLET-003 | Transaction arithmetic có thể tạo balance âm, nhưng form ví chặn giá trị âm → mọi ví cho phép âm qua các đường thao tác được hỗ trợ. | PARTIAL | Không thể nhập/chỉnh balance âm qua form; hành vi phụ thuộc luồng thao tác. | P1 / S | Phụ thuộc validation và transaction tests. Rủi ro: không để UI/persistence chặn giá trị mà business rule cho phép. AC: transaction hợp lệ có thể làm số dư âm và UI thể hiện đúng. Verify form/repository tests. Bằng chứng: [wallet_form_viewmodel.dart](../lib/features/wallets/presentation/form/wallet_form_viewmodel.dart#L65), [transaction_repository_impl.dart](../lib/features/transactions/data/repositories/transaction_repository_impl.dart#L181). |
| GAP-WALLET-003 | Archive và xóa vĩnh viễn ví | BR-WALLET-004; quyết định: chỉ xóa vĩnh viễn ví đã archive không còn transaction | Repository có thao tác delete, schema không có archive state → archive giữ lịch sử và loại ví khỏi lựa chọn transaction mới; chỉ cho hard-delete khi ví đã archive và không có transaction liên quan. | MISSING | Có thể mất ngữ cảnh lịch sử; không biểu diễn được vòng đời ví đã ngừng dùng. | P1 / L | Phụ thuộc schema/migration, DAO/repository, selectors, history/report. Rủi ro migration/FK ảnh hưởng dữ liệu cũ. AC: archived wallet không chọn cho transaction mới nhưng vẫn xem history; hard-delete bị chặn nếu còn transaction và chỉ thực hiện được khi đã archive, không còn liên kết. Verify migration, repository và FK runtime tests. Bằng chứng: [wallet_repository_impl.dart](../lib/features/wallets/data/repositories/wallet_repository_impl.dart#L77), [wallets_table.dart](../lib/database/tables/wallets_table.dart#L83), [transactions_table.dart](../lib/database/tables/transactions_table.dart#L100). |
| GAP-WALLET-004 | Lịch sử điều chỉnh balance | BR-WALLET-005 | Có thể sửa balance nhưng chưa thấy adjustment record riêng → điều chỉnh có thời gian, ví, giá trị/direction, ghi chú tùy chọn; không tính vào income/expense/budget. | MISSING | Không truy vết được lý do balance thay đổi; báo cáo không phân biệt điều chỉnh với dòng tiền. | P2 / M | Phụ thuộc quyết định chi tiết record, schema/migration và aggregation. Rủi ro: tính adjustment vào thu/chi. AC: adjustment đổi balance, xem lại được, không ảnh hưởng thu/chi/budget. Verify persistence và aggregation tests. Bằng chứng: [transactions_table.dart](../lib/database/tables/transactions_table.dart#L100). |
| GAP-TRAN-001 | Tính đúng balance khi sửa/xóa transaction | BR-TRANSACTION-002 | CRUD cập nhật wallet balance trong Drift transaction → balance luôn bằng tác động của các transaction còn lại, bao gồm đổi amount/category/wallet. | UNVERIFIED | Sai balance ảnh hưởng tổng ví và báo cáo. Transaction wrapper hạn chế ghi dở nhưng chưa chứng minh phép tính đúng mọi trường hợp. | P1 / M | Phụ thuộc repository tests/test DB. Rủi ro: test có thể phát hiện dữ liệu đã lệch mà chưa có chính sách đối soát. AC: sửa field hoàn tác tác động cũ và áp dụng tác động mới đúng một lần; xóa hoàn tác đúng; lỗi ghi rollback cả transaction lẫn balance. Verify targeted tests; chưa thấy trong test set đã rà. Bằng chứng: [transaction_repository_impl.dart](../lib/features/transactions/data/repositories/transaction_repository_impl.dart#L149), update #L209, delete #L311. |
| GAP-DEBT-001 | Theo dõi từng khoản vay/cho vay và repayment | BR-INCOME-001, BR-DEBT-001, BR-TRANSACTION-002; quyết định: chỉ cần số tiền và lần trả/thu hồi | Có category `debt`/`loan` tác động balance nhưng không có obligation, outstanding amount hoặc repayment link → mỗi khoản có số tiền, nhiều repayment/collection và remaining principal được tính lại khi sửa/xóa. Không cần lưu party/due date. | MISSING | Không biết còn phải trả/thu hồi bao nhiêu; repayment không gắn với nghĩa vụ cụ thể. | P1 / XL | Phụ thuộc domain/schema/migration, transaction flow, reports. Rủi ro: transaction debt/loan cũ chưa gắn được với obligation; không tự suy diễn/backfill. AC: vay 500,000, trả 200,000 còn 300,000; repayment sửa/xóa tính lại principal; không tính principal vào income/expense. Verify domain/persistence/report tests. Bằng chứng: [categories_table.dart](../lib/database/tables/categories_table.dart#L123), [transactions_table.dart](../lib/database/tables/transactions_table.dart#L100). |
| GAP-REPORT-001 | Debt/loan trong tổng income/expense | BR-INCOME-001, BR-DEBT-001, BR-BUDGET-002, BR-DASHBOARD-001 | Aggregation tính debt là income, loan là expense → chỉ income/expense thực được cộng; debt, loan, repayment, transfer không ảnh hưởng totals/budget. | INCORRECT | Sai tổng tháng, category chart và budget usage. | P1 / M | Phụ thuộc semantics transaction/debt. Rủi ro: totals lịch sử thay đổi khi sửa phân loại. AC: debt/loan/repayment/transfer không làm đổi thu/chi/budget; income/expense thực vẫn được tính đúng. Verify monthly report và budget tests. Bằng chứng: [transaction_repository_impl.dart](../lib/features/transactions/data/repositories/transaction_repository_impl.dart#L426), category expense #L501. |
| GAP-TRAN-002 | Tốc độ nhập transaction | BR-TRANSACTION-001; Project Context §§5, 7 | Đã có form một màn hình, mặc định expense, cần amount/category/wallet; chưa thấy quy tắc prefill category/wallet theo thói quen → ưu tiên amount/type, essential information và cho phép đổi giá trị điền sẵn. | PARTIAL | Có thể thêm thao tác lặp lại; cách chọn defaults chưa được quyết định bằng trial. | P2 / S | Phụ thuộc feedback sử dụng; không tự đặt quy tắc “recent”. Rủi ro: default sai category. AC: amount/type dễ nhập; category/wallet prefill theo quy tắc được chốt và vẫn sửa được; note optional, ngày cũ được phép. Verify usability và widget tests. Bằng chứng: [transaction_form_state.dart](../lib/features/transactions/presentation/form/transaction_form_state.dart#L1), [add_transaction_page.dart](../lib/features/transactions/presentation/form/add_transaction_page.dart). |
| GAP-CAT-001 | Chọn category cha cho transaction | BR-CATEGORY-001 | Picker mở danh sách con khi cha có children, không chọn cha trực tiếp → transaction có thể gắn vào cha hoặc con. | CONFLICT | Không thể ghi nhận giao dịch gắn trực tiếp vào category cha như rule cho phép. | P2 / S | Phụ thuộc picker và report drill-down. Rủi ro: chart phải phân biệt transaction trực tiếp tại cha với tổng roll-up. AC: chọn được cả cha và con; selection được lưu và xuất hiện trong history. Verify widget/repository tests. Bằng chứng: [hierarchical_category_picker.dart](../lib/features/categories/presentation/widgets/hierarchical_category_picker.dart#L146). |
| GAP-REPORT-002 | Roll-up và drill-down cây category | BR-DASHBOARD-001 | Aggregation nhóm theo category gắn trực tiếp → overview cộng expense của con vào cha, không cộng trùng; drill-down tách transaction gắn trực tiếp và từng con. | PARTIAL | Chart chưa thể hiện tổng theo nhóm như mục tiêu; cha hiện cũng chưa chọn trực tiếp được. | P2 / M | Phụ thuộc GAP-CAT-001 và aggregation/UI tests. Rủi ro: cộng cha và con đồng thời gây double count. AC: parent total gồm direct + children; overview không hiển thị các subtotal chồng nhau; drill-down đủ direct/child transactions. Verify aggregation/widget tests. Bằng chứng: [transaction_repository_impl.dart](../lib/features/transactions/data/repositories/transaction_repository_impl.dart#L517), [hierarchical_category_picker.dart](../lib/features/categories/presentation/widgets/hierarchical_category_picker.dart#L146). |
| GAP-BUDGET-001 | Budget lặp tháng và lịch sử mức | BR-BUDGET-001; quyết định: thay đổi có hiệu lực ngay tháng hiện tại | Schema lưu amount và start/end date cho từng budget row, chưa thấy recurring history → budget tự lặp hàng tháng; thay đổi áp dụng ngay tháng hiện tại và các tháng sau, tháng trước giữ mức cũ. | MISSING | Phải quản lý kỳ rời và chưa giữ lịch sử mức theo tháng như yêu cầu. | P1 / L | Phụ thuộc schema/migration và UI. Rủi ro: cần ánh xạ các budget date-range hiện hữu mà không làm sai lịch sử. AC: tự lặp theo tháng dương lịch; sửa giữa tháng có hiệu lực ngay tháng đó và về sau; tháng trước giữ mức cũ. Verify migration/month-boundary tests. Bằng chứng: [budgets_table.dart](../lib/database/tables/budgets_table.dart#L147), [budget_form.dart](../lib/features/budget/presentation/form/widgets/budget_form.dart#L23), [budget_repository_impl.dart](../lib/features/budget/data/repositories/budget_repository_impl.dart#L66). |
| GAP-BUDGET-002 | Ngăn budget cha/con chồng lấn | BR-BUDGET-002 | Có logic tính spending category cha gồm con; chưa xác minh create/edit chặn parent-child cùng tháng → không cho hai budget chồng lấn trong cùng kỳ. | UNVERIFIED | Có thể biểu diễn cùng khoản expense trong nhiều budget và làm summary gây hiểu nhầm. | P1 / M | Phụ thuộc validation create/edit và quy ước kỳ tháng. Rủi ro: budget overlap cũ cần xử lý minh bạch, không tự xóa. AC: chặn parent/child cùng tháng; vẫn cho category không liên quan; debt/loan/transfer không được tính. Verify add/edit tests. Bằng chứng: [budget_viewmodel.dart](../lib/features/budget/presentation/viewmodel/budget_viewmodel.dart#L178), [budgets_table.dart](../lib/database/tables/budgets_table.dart#L147). |
| GAP-DB-001 | Kiểm chứng migration | BR-DATA-001 và các BR làm thay đổi schema | Schema version 10 có upgrade tuần tự nhưng chưa thấy migration tests → upgrade từ các version còn hỗ trợ phải giữ và đọc được dữ liệu hiện có. | UNVERIFIED | Schema mới cho archive, adjustment, debt hoặc recurring budget có thể làm dữ liệu local cũ không truy cập được/sai lệch. | P1 / M | Phụ thuộc fixture database cũ và migration test harness. Rủi ro cao vì dữ liệu tài chính local. AC: mọi version hỗ trợ upgrade thành công; records wallet/category/transaction/budget còn nguyên; constraint hoạt động đúng. Verify migration tests. Bằng chứng: [app_database.dart](../lib/database/app_database.dart#L33), [test directory](../test/). |
| GAP-NFR-001 | Offline cold start | BR-DATA-001, BR-USER-001 | Dữ liệu nghiệp vụ lưu local nhưng startup chờ Firebase initialize → xác minh app mở và dùng nghiệp vụ khi mất mạng/Firebase unavailable. | UNVERIFIED | Có thể không truy cập được dữ liệu local dù persistence dùng SQLite. | P1 / M | Phụ thuộc startup/auth. Rủi ro: thay đổi Firebase init có thể ảnh hưởng flow còn phụ thuộc Firebase. AC: cold start offline mở được dữ liệu; CRUD local tồn tại sau restart. Verify runtime offline test. Bằng chứng: [main.dart](../lib/main.dart#L10), [app_database.dart](../lib/database/app_database.dart#L68). |

## 3. Requirement Traceability Matrix

| Requirement / BR | Kết quả đối chiếu | Gap |
|---|---|---|
| Product Context: financial journal, quick entry, monthly spending | Feature hiện có; tốc độ nhập và report semantics còn thiếu/chưa xác minh. | GAP-TRAN-002, GAP-REPORT-001, GAP-REPORT-002 |
| BR-USER-001 — không cần auth/profile | Google Auth và profile flow còn trong source. | GAP-AUTH-001 |
| BR-WALLET-001 — nhiều ví, loại do người dùng đặt | Có nhiều ví, name và icon; quyết định xác nhận name/icon là đủ. | Không có gap |
| BR-WALLET-002 — ví mới số dư 0 | Form yêu cầu số dư đầu kỳ dù DB default 0. | GAP-WALLET-001 |
| BR-WALLET-003 — cho phép âm | Transaction arithmetic có thể âm; form ví từ chối âm. | GAP-WALLET-002 |
| BR-WALLET-004 — archive ví | Chưa có archive state; hard-delete hiện diện; đã chốt điều kiện xóa vĩnh viễn. | GAP-WALLET-003 |
| BR-WALLET-005 — adjustment có history | Chưa thấy adjustment record riêng. | GAP-WALLET-004 |
| BR-TRANSACTION-001 — amount/type/category/wallet; note optional; past date | Form/schema có các dữ liệu này; hành vi prefill nhanh chưa được xác nhận. | GAP-TRAN-002 |
| BR-TRANSACTION-002 — sửa/xóa cập nhật balance và outstanding | Balance cập nhật trong transaction; tính đúng mọi edge case chưa được kiểm thử; outstanding chưa có mô hình. | GAP-TRAN-001, GAP-DEBT-001 |
| BR-INCOME-001 — debt/loan tách khỏi thu/chi | Dashboard đang tính debt là income, loan là expense. | GAP-REPORT-001 |
| BR-DEBT-001 — theo dõi khoản và repayment | Không thấy obligation/repayment liên kết riêng. | GAP-DEBT-001 |
| BR-TRANSFER-001 — chuyển ví không tạo transaction | Repository cập nhật hai ví trong database transaction, không insert transaction. Chưa có kết luận gap từ source; cần test. | Test verification |
| BR-CATEGORY-001 — cây một cấp, chọn cha hoặc con | Có hierarchy; picker không chọn cha có con. | GAP-CAT-001, GAP-REPORT-002 |
| BR-CATEGORY-002 — chuyển transaction sang category cùng type khi xóa | Repository kiểm tra cùng type và chuyển transaction; chặn xóa cha còn con. Quyết định xóa budget cascade phù hợp schema. | Không thấy gap |
| BR-CATEGORY-003 — category đã dùng không đổi type; rename áp dụng history | Cùng type cho cha/con được validate; chưa xác minh guard đổi type category đã có transaction trên mọi update path. | Cần xác minh, chưa ghi thành gap đã kết luận |
| BR-BUDGET-001 — tháng lặp, lịch sử mức | Budget lưu date range riêng, không thấy recurrence/history. | GAP-BUDGET-001 |
| BR-BUDGET-002 — chỉ expense, cha gồm con, không overlap | Có một phần tính hierarchy; overlap chưa xác minh; loan classification ảnh hưởng eligible spend. | GAP-REPORT-001, GAP-BUDGET-002 |
| BR-BUDGET-003 — vượt mức vẫn ghi và hiển thị | Có UI over-budget, không thấy chặn ghi transaction. Chưa ghi nhận gap; nên regression test. | Test verification |
| BR-CURRENCY-001 — VND integer precision | Amount kiểu integer và có formatter VND. Chưa runtime verify boundary. | Test verification |
| BR-DASHBOARD-001 — monthly totals/category roll-up/budget progress | Dashboard có; debt/loan và category hierarchy chưa đáp ứng mục tiêu. | GAP-REPORT-001, GAP-REPORT-002 |
| BR-DATA-001 — dữ liệu local/offline thuộc người dùng | Drift local; không có userId phù hợp giai đoạn một người dùng; auth startup cần offline verification. | GAP-AUTH-001, GAP-NFR-001 |
| BR-SYNC-001 — chưa cần cloud sync | Firestore dependency/DI có nhưng chưa thấy sync ở business repositories; absence phù hợp mục tiêu. | Không phải gap |
| BR-BACKUP-001 — chưa cần backup/restore | Không thấy backup/restore; absence phù hợp mục tiêu. | Không phải gap |
| Savings goals, export, multi-user, friends, iOS sau này | Ngoài yêu cầu hiện tại/tương lai chưa chốt. | Ngoài phạm vi, không phải gap |

## 4. Danh sách Gap theo Module

- **Authentication/startup:** GAP-AUTH-001, GAP-NFR-001.
- **Wallet:** GAP-WALLET-001 đến GAP-WALLET-004.
- **Transaction/debt:** GAP-TRAN-001, GAP-TRAN-002, GAP-DEBT-001.
- **Category:** GAP-CAT-001.
- **Budget:** GAP-BUDGET-001, GAP-BUDGET-002.
- **Financial reports:** GAP-REPORT-001, GAP-REPORT-002.
- **Database/migrations:** GAP-DB-001.
- **Transfer:** chưa thấy gap qua source review; cần tests xác minh.
- **Cloud sync, backup/restore, export, savings goals:** không yêu cầu hiện tại; không phải gap.

## 5. Danh sách Gap theo Priority

### P1

GAP-AUTH-001, GAP-WALLET-001, GAP-WALLET-002, GAP-WALLET-003, GAP-TRAN-001, GAP-DEBT-001, GAP-REPORT-001, GAP-BUDGET-001, GAP-BUDGET-002, GAP-DB-001, GAP-NFR-001.

### P2

GAP-WALLET-004, GAP-TRAN-002, GAP-CAT-001, GAP-REPORT-002.

## 6. Dependency Map

```text
GAP-AUTH-001 (bỏ yêu cầu đăng nhập)
  └─ startup/routing và các phụ thuộc Firebase còn lại
      └─ GAP-NFR-001 (xác minh offline cold start)

GAP-WALLET-003 (archive + xóa có điều kiện)
  ├─ Drift schema/migration ── GAP-DB-001
  ├─ wallet DAO/repository và wallet selectors
  └─ transaction history/reports

GAP-DEBT-001 (obligation và repayment records)
  ├─ transaction semantics/balance ── GAP-TRAN-001
  ├─ income/expense aggregation ── GAP-REPORT-001
  └─ budget eligible spending ── GAP-BUDGET-002

GAP-CAT-001 (cho chọn category cha)
  └─ roll-up/drill-down ── GAP-REPORT-002

GAP-BUDGET-001 (recurrence và historical values)
  ├─ schema/migration ── GAP-DB-001
  └─ budget views và period queries

GAP-WALLET-004 (adjustment history)
  ├─ schema/migration ── GAP-DB-001
  └─ loại trừ khỏi report/budget
```

## 7. Rủi ro mất hoặc sai lệch dữ liệu

1. **Xóa ví có transaction:** transaction có foreign key tới wallet nhưng wallet không có archive state. Kết quả delete thực tế phụ thuộc SQLite foreign-key enforcement, cần runtime test. Mục tiêu yêu cầu archive và chỉ hard-delete khi archived, không còn transaction.
2. **Balance lưu trữ so với transaction ledger:** balance lưu trực tiếp trên wallet và được cập nhật khi create/update/delete transaction. Sai phép tính hoàn tác/áp dụng lại sẽ làm lệch tổng ví. Transaction wrapper không thay thế việc xác minh số học.
3. **Khoản vay thiếu ledger nghĩa vụ:** `debt`/`loan` làm thay đổi balance nhưng không có outstanding/repayment relationship; không truy ra được khoản phải trả/thu hồi còn lại.
4. **Thay đổi báo cáo lịch sử:** sửa phân loại debt/loan sẽ làm thay đổi totals quá khứ và có thể thay budget usage. Cần xác nhận tính toán lại từ transactions cũ.
5. **Xóa category và budget cascade:** schema khai báo cascade budget khi xóa category, phù hợp quyết định đã chốt. Cần kiểm tra FK runtime và tính atomic giữa chuyển transaction, xóa category.
6. **Schema upgrade:** DB hiện version 10, có migration nhưng chưa thấy migration tests. Thêm archive/adjustment/loan/recurring budget cần kiểm tra nâng cấp bảo toàn dữ liệu.
7. **Transaction ngày cũ:** nghiệp vụ cho nhập ngày trước; balance thay đổi theo thao tác ghi nhận. Chưa thấy tái dựng balance theo thứ tự ngày giao dịch. Cần kiểm tra mô hình balance và tách biệt với báo cáo theo ngày.

## 8. Các vấn đề cần xác minh bằng Tests/Runtime

Không chạy tests/build trong bước này. Test hiện có được rà gồm model, widget, category picker/tree, category delete forwarding và monthly budget comparison. Chưa thấy repository/migration coverage cho:

- Transaction create/update/delete: đổi amount/category/wallet, balance âm, rollback khi lỗi, sửa/xóa lặp lại.
- Transfer: hai balance đổi bằng nhau, không sinh transaction, rollback khi một ví không hợp lệ; xác minh validation amount và source/target.
- Wallet lifecycle: archive ẩn khỏi lựa chọn tạo mới nhưng giữ history; xóa vĩnh viễn chỉ khi archived và không còn transaction.
- Initial/negative balance: ví mới bằng 0; thao tác hợp lệ có thể tạo số âm.
- Debt/loan: trả một phần, sửa/xóa repayment, tính lại outstanding, loại khỏi income/expense/budget.
- Category: chọn được cha/con; cha-con cùng type; chặn xóa cha còn con; xác minh category đã dùng không đổi type.
- Budget: hiệu lực tháng hiện tại và tương lai, lịch sử tháng trước, chặn overlap cha/con, expense con roll-up đúng, loan bị loại, vượt mức vẫn lưu.
- Dashboard: debt/loan không nằm trong thu/chi; roll-up không double count; drill-down tách khoản gắn cha và child.
- Migration: upgrade từ các schema cũ còn hỗ trợ, giữ records và kiểm tra foreign keys.
- Offline: cold start khi mất mạng/Firebase unavailable; local data còn sau restart.
- VND/input: 1.234.567 VND lưu/hiển thị nguyên vẹn; note optional, ngày cũ được chấp nhận.

## 9. Quyết định và câu hỏi còn lại

### Quyết định đã xác nhận

1. Không có trường wallet type riêng; tên và icon là đủ.
2. Chỉ xóa vĩnh viễn wallet đã archive khi không có transaction liên quan.
3. Khoản vay/cho vay chỉ cần amount và các lần trả/thu hồi; không cần party hoặc due date.
4. Category cha và con phải cùng type.
5. Chặn xóa category cha khi còn category con; phải xóa hoặc chuyển con trước.
6. Xóa category đồng thời xóa budget gắn với category đó.
7. Budget thay đổi có hiệu lực ngay tháng hiện tại và các tháng sau; tháng trước giữ mức lịch sử.

### Chi tiết còn cần xác định khi thiết kế/đánh giá

- BR-WALLET-005 xác nhận adjustment có lịch sử nhưng chưa quy định chi tiết note/direction representation. Không tự mở rộng thành business rule mới.
- Project Context ưu tiên nhập nhanh nhưng chưa chốt default theo wallet/category gần dùng nhất. Đánh giá qua trial trước khi quy định.
- Transaction `debt`/`loan` lịch sử chưa có obligation ID. Nếu triển khai GAP-DEBT-001, cần quyết định cách biểu diễn chúng; không tự suy diễn khoản vay từ category.
- Cần xác định schema versions nào phải tiếp tục hỗ trợ khi lập kế hoạch migration.

Không còn câu hỏi nghiệp vụ nào trong 7 câu clarification ban đầu chưa được trả lời.

## 10. Thứ tự xử lý sơ bộ

1. **Xác lập baseline integrity:** kiểm tra balance transaction, transfer atomicity, foreign-key behavior và migration đang có.
2. **Lập kế hoạch data model:** archive/permanent delete, adjustment history, loan/repayment và recurring budget cùng migration/backfill.
3. **Đồng bộ access/offline với mục tiêu:** bỏ phụ thuộc sign-in cho trial và xác minh cold start offline; giữ nguyên dữ liệu local.
4. **Sửa semantics tài chính:** tách debt/loan/repayment khỏi income/expense và budget; kiểm tra lại báo cáo lịch sử.
5. **Hoàn thiện vòng đời và balance wallet:** số dư đầu 0, cho phép âm, archive và adjustment có history.
6. **Căn chỉnh category/report:** chọn được category cha; xác minh type protection; roll-up/drill-down không double count.
7. **Hoàn thiện recurring budget:** giữ lịch sử tháng, cập nhật hiệu lực từ tháng hiện tại và chặn overlap parent/child.
8. **Đánh giá quick entry trong trial:** dùng hành vi thực tế của chủ dự án để quyết định defaults và phạm vi tính năng.

Đây là thứ tự sơ bộ dựa trên phụ thuộc và rủi ro, chưa phải kế hoạch triển khai được phê duyệt. Không hàm ý cần đổi công nghệ hoặc tái cấu trúc kiến trúc.
