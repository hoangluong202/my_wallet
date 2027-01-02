# Business Rules — My Wallet

## Phạm vi và trạng thái

- **AS-IS:** Hành vi đang có trong source hoặc được ghi nhận trong Project Discovery.
- **TO-BE:** Quy tắc đã được người dùng xác nhận trong Project Context hoặc phỏng vấn nghiệp vụ.
- **GAP:** Khác biệt giữa AS-IS và TO-BE, hoặc phần còn chưa được xác định.
- Rule ID ổn định; trạng thái dùng `Confirmed` hoặc `Open`.

## Business Rules

### BR-USER-001 — Không yêu cầu xác thực hoặc hồ sơ người dùng trong giai đoạn thử nghiệm

- **Module:** User and Authentication
- **Mô tả:** My Wallet trước mắt chỉ do chủ dự án sử dụng; không cần đăng nhập hoặc hồ sơ người dùng.
- **Điều kiện:** Người dùng mở ứng dụng trong giai đoạn thử nghiệm hiện tại.
- **Kết quả mong muốn:** Có thể vào ứng dụng để quản lý tài chính mà không cần xác thực; không cần màn hình hồ sơ.
- **Edge cases:** Nếu sản phẩm mở rộng cho người khác, cách đăng nhập và phân tách dữ liệu cần được quyết định lại.
- **Acceptance criteria:** Người dùng thử nghiệm truy cập được chức năng nghiệp vụ mà không cần Google sign-in; không yêu cầu tên hoặc email hồ sơ.
- **Trạng thái:** Confirmed.
- **AS-IS/GAP:** Source hiện có Google sign-in qua Firebase Auth và lưu hồ sơ cục bộ. Đây là khác biệt với mục tiêu hiện tại.

### BR-WALLET-001 — Quản lý nhiều ví với loại ví do người dùng đặt

- **Module:** Wallet Management
- **Mô tả:** Người dùng có thể tạo nhiều ví đại diện cho các nguồn tiền riêng và tự đặt loại ví.
- **Điều kiện:** Người dùng tạo ví.
- **Kết quả mong muốn:** Có thể phân biệt các nguồn tiền như tiền mặt, tài khoản hoặc ví điện tử; danh sách loại không bị giới hạn cố định.
- **Edge cases:** Chưa xác định liệu “loại ví” là một trường riêng hay chỉ là cách người dùng đặt tên ví.
- **Acceptance criteria:** Có thể tạo và phân biệt từ hai ví trở lên; thông tin loại ví do người dùng cung cấp.
- **Trạng thái:** Confirmed.
- **AS-IS/GAP:** Source có tên, số dư và icon nhưng không có trường loại ví.

### BR-WALLET-002 — Ví mới bắt đầu từ số dư 0

- **Module:** Wallet Management
- **Mô tả:** Khi tạo ví, số dư ban đầu là 0; không nhập số dư hiện có trước khi bắt đầu dùng app.
- **Điều kiện:** Tạo ví mới.
- **Kết quả mong muốn:** Số dư thay đổi theo giao dịch được ghi nhận kể từ đó, bao gồm giao dịch được nhập thủ công với ngày cũ.
- **Edge cases:** Có thể ghi giao dịch cũ hơn ngày bắt đầu sử dụng; người dùng không cần nhập lịch sử trước đó.
- **Acceptance criteria:** Ví mới hiển thị số dư 0; không yêu cầu nhập số dư đầu kỳ.
- **Trạng thái:** Confirmed.
- **AS-IS/GAP:** Form hiện yêu cầu nhập số dư ban đầu.

### BR-WALLET-003 — Số dư ví được phép âm

- **Module:** Wallet Management
- **Mô tả:** Mọi ví đều có thể có số dư âm.
- **Điều kiện:** Giao dịch hoặc điều chỉnh làm số dư thấp hơn 0.
- **Kết quả mong muốn:** App vẫn ghi nhận và thể hiện số dư âm; không chặn theo loại ví.
- **Edge cases:** Số dư âm có thể phản ánh thấu chi, khoản nợ, hoặc giao dịch chưa được cân đối.
- **Acceptance criteria:** Một giao dịch hợp lệ được lưu dù khiến số dư ví âm.
- **Trạng thái:** Confirmed.
- **AS-IS/GAP:** Luồng cập nhật số dư cho phép số âm; form sửa số dư ví hiện từ chối số âm.

### BR-WALLET-004 — Lưu trữ ví đã ngừng sử dụng

- **Module:** Wallet Management
- **Mô tả:** Ví đã ngừng sử dụng được lưu trữ, không xuất hiện trong lựa chọn cho giao dịch mới; dữ liệu lịch sử vẫn được giữ.
- **Điều kiện:** Người dùng không còn dùng một ví nhưng muốn xem lại lịch sử.
- **Kết quả mong muốn:** Giao dịch cũ tiếp tục được tính vào báo cáo theo ngày giao dịch; ví lưu trữ không nhận giao dịch mới.
- **Edge cases:** Chỉ được xóa vĩnh viễn khi ví đã lưu trữ và không còn transaction liên quan.
- **Acceptance criteria:** Ví lưu trữ không xuất hiện trong lựa chọn ví mới; lịch sử và báo cáo cũ vẫn truy cập được.
- **Trạng thái:** Confirmed.
- **Xóa vĩnh viễn** — Trong chi tiết ví đã lưu trữ, chọn `Delete permanently`. Nếu còn giao dịch, điều chỉnh số dư hay lịch sử trả nợ hoặc thu hồi, ứng dụng giải thích lý do và giữ nguyên ví. Nếu đủ điều kiện, ứng dụng hiển thị tên ví và số dư sẽ bị loại khỏi tổng. Khi xác nhận, ứng dụng kiểm tra lại điều kiện và số dư trong cùng giao dịch cơ sở dữ liệu. Việc xóa không hoàn tác các lần chuyển tiền giữa ví.

### BR-WALLET-005 — Điều chỉnh số dư có lưu lịch sử

- **Module:** Wallet Management
- **Mô tả:** Khi số dư trong app lệch với thực tế, người dùng ghi một điều chỉnh có lưu dấu vết.
- **Điều kiện:** Số dư cần khớp lại với số dư thực tế.
- **Kết quả mong muốn:** Điều chỉnh thay đổi số dư ví nhưng không được tính là thu nhập hoặc chi phí. Có thể lưu ghi chú, thời điểm và ví liên quan.
- **Edge cases:** Điều chỉnh có thể tăng hoặc giảm số dư.
- **Acceptance criteria:** Sau điều chỉnh, số dư thay đổi đúng; khoản điều chỉnh có thể tra cứu và không xuất hiện trong tổng thu/chi.
- **Trạng thái:** Confirmed.
- **AS-IS/GAP:** Source chưa có loại bản ghi điều chỉnh riêng.

### BR-TRANSACTION-001 — Giao dịch yêu cầu số tiền, loại, danh mục và ví

- **Module:** Transaction Management
- **Mô tả:** Giao dịch cần có số tiền, loại, danh mục và ví. Danh mục/ví có thể được điền sẵn để ghi nhanh và người dùng có thể thay đổi.
- **Điều kiện:** Tạo giao dịch.
- **Kết quả mong muốn:** Giao dịch có đủ thông tin để cập nhật số dư, báo cáo và ngân sách.
- **Edge cases:** Ghi chú không bắt buộc; giao dịch có thể nhập với ngày trước khi bắt đầu dùng app.
- **Acceptance criteria:** Không lưu giao dịch thiếu bốn trường bắt buộc; cho phép lưu giao dịch không có ghi chú và có ngày cũ.
- **Trạng thái:** Confirmed.
- **AS-IS/GAP:** Source yêu cầu amount, category và wallet; có ngày và note tùy chọn. Trong pha dùng thử, form mặc định expense, tập trung vào số tiền và yêu cầu chọn ví đang hoạt động cùng danh mục đúng loại. Chính sách điền sẵn còn chờ phản hồi.

### BR-TRANSACTION-002 — Sửa hoặc xóa giao dịch cập nhật số dư liên quan

- **Module:** Transaction Management
- **Mô tả:** Sửa hoặc xóa giao dịch phải cập nhật lại số dư ví; giao dịch trả nợ/thu hồi cũng phải tính lại số còn phải trả/thu hồi.
- **Điều kiện:** Người dùng sửa hoặc xóa giao dịch.
- **Kết quả mong muốn:** Số dư ví và khoản vay/cho vay còn lại phản ánh các giao dịch hiện còn.
- **Edge cases:** Nếu xóa một lần trả nợ 200.000đ trên khoản nợ 500.000đ, số còn nợ trở lại 500.000đ.
- **Acceptance criteria:** Sửa khoản trả từ 200.000đ thành 150.000đ làm số còn nợ tăng 50.000đ; xóa khoản trả khôi phục số nợ tương ứng.
- **Trạng thái:** Confirmed.
- **AS-IS/GAP:** Mỗi lần thanh toán lưu ví thực hiện. Khi sửa giao dịch gốc sang ví khác, các lần trả hoặc thu trước đó vẫn thuộc ví ban đầu.

### BR-TRANSACTION-003 — Tách giao dịch thu hoặc chi

- Chỉ tách giao dịch từ 2đ trở lên trong ví đang hoạt động. Không tách giao dịch vay, cho vay hay giao dịch có hồ sơ công nợ.
- Mỗi phần có số tiền tối thiểu 1đ, danh mục cùng loại với giao dịch gốc và ghi chú riêng. Khi chia đều, các phần đầu lần lượt nhận thêm 1đ cho đến khi hết phần dư.
- Khi sửa số tiền, phần cuối nhận số còn lại. Khi sửa phần cuối, phần ngay trước đó tự điều chỉnh. Tổng các phần phải bằng số tiền gốc.
- Sau xác nhận, phần đầu giữ ID và thời điểm tạo ban đầu. Các phần còn lại có ID mới. Mọi phần giữ cùng ví và ngày giờ giao dịch, có thể sửa hoặc xóa độc lập. Không có liên kết để tự động gộp lại.
- Kiểm tra lại dữ liệu gốc và lưu tất cả trong cùng một giao dịch SQLite. Không ghi lại số dư ví. Nếu dữ liệu đã thay đổi hoặc lưu thất bại, hủy toàn bộ lần tách.

### BR-INCOME-001 — Thu nhập và chi phí phân biệt với vay/cho vay

- **Module:** Income and Expense
- **Mô tả:** Thu nhập và chi phí là các loại riêng. Tiền vay không phải thu nhập; tiền cho người khác vay không phải chi phí.
- **Điều kiện:** Ghi nhận khoản thu, chi, vay hoặc cho vay.
- **Kết quả mong muốn:** Vay làm tăng tiền trong ví nhưng không tăng tổng thu nhập; cho vay làm giảm tiền trong ví nhưng không tăng tổng chi phí.
- **Edge cases:** Hoàn trả nợ hoặc thu hồi tiền đã cho vay không phải thu nhập/chi phí.
- **Acceptance criteria:** Tổng thu nhập chỉ gồm thu nhập thực; tổng chi phí chỉ gồm chi phí thực; các khoản vay/cho vay/hoàn trả không làm sai hai tổng đó.
- **Trạng thái:** Confirmed.
- **AS-IS/GAP:** Biểu đồ tháng và tổng thu chi ở Transactions chỉ tính giao dịch thu nhập và chi phí. Số dư thực tế của ví vẫn phản ánh tiền vay, cho vay và hoàn trả.

### BR-DEBT-001 — Theo dõi từng khoản vay/cho vay và các lần hoàn trả

- **Module:** Income and Expense
- **Mô tả:** Theo dõi từng khoản vay hoặc cho vay riêng, số tiền còn lại và các lần thanh toán; giai đoạn hiện tại chỉ theo dõi tiền gốc, không tính lãi/phí.
- **Điều kiện:** Người dùng vay tiền hoặc cho người khác vay.
- **Kết quả mong muốn:** Khoản vay làm tăng số dư ví và khoản phải trả; khoản cho vay làm giảm số dư ví và tạo khoản phải thu. Trả/thu hồi cập nhật số dư ví và số còn lại nhưng không được tính vào chi phí/thu nhập.
- **Edge cases:** Cho phép trả hoặc thu hồi một phần nhiều lần; sửa/xóa repayment phải tính lại số còn lại.
- **Acceptance criteria:** Vay 500.000đ rồi trả 200.000đ cho kết quả còn nợ 300.000đ; khoản đó không nằm trong tổng chi phí.
- **Trạng thái:** Confirmed. Giai đoạn hiện tại chỉ yêu cầu số tiền gốc và các lần trả/thu hồi; không yêu cầu đối tác hoặc hạn trả.
- Khi trả nợ hoặc thu hồi tiền cho vay, ứng dụng chọn sẵn ví của giao dịch gốc. Có thể chọn ví khác cho từng lần. Nếu ví gốc đã lưu trữ, người dùng cần chọn ví đang hoạt động. Khi sửa, ứng dụng chọn sẵn ví của lần thanh toán đó. Đổi ví sẽ hoàn tác số tiền ở ví cũ và ghi nhận số tiền mới ở ví đã chọn.
- Khi xác nhận xóa một khoản trong **Debts and loans**, ứng dụng xóa giao dịch gốc, hồ sơ và tất cả lần thanh toán của khoản đó, đồng thời đảo các biến động số dư trên từng ví. Nếu có lỗi, toàn bộ thay đổi được hoàn tác. Xóa một lần thanh toán riêng lẻ giữ lại giao dịch gốc.
- **AS-IS/GAP:** Giao dịch vay và cho vay mới có hồ sơ gốc cùng lịch sử hoàn trả. Khi mở Debts and loans, ứng dụng xóa hồ sơ thiếu giao dịch gốc nếu chưa có lần hoàn trả nào. Nếu có lịch sử hoàn trả, người dùng có thể xác nhận xóa cả hồ sơ và lịch sử. Việc dọn hồ sơ không thay đổi số dư ví. Hồ sơ chỉ cho xem nếu còn giao dịch gốc nhưng thiếu ví, thiếu danh mục hoặc số tiền hay loại giao dịch gốc không khớp.

### BR-TRANSFER-001 — Transfer giữa các ví không tạo transaction

- **Module:** Wallet Transfer
- **Mô tả:** Chuyển tiền giữa các ví của người dùng chỉ cập nhật số dư ví nguồn và ví đích.
- **Điều kiện:** Người dùng chuyển tiền giữa hai ví khác nhau.
- **Kết quả mong muốn:** Không tạo transaction thu/chi; transfer không ảnh hưởng tổng thu nhập, chi phí hoặc ngân sách.
- **Edge cases:** Số dư ví có thể âm theo BR-WALLET-003.
- **Acceptance criteria:** Chuyển 1.000.000đ làm ví nguồn giảm và ví đích tăng cùng số tiền; không thêm transaction.
- **Trạng thái:** Confirmed.
- **AS-IS/GAP:** Source đã cập nhật hai số dư trong database transaction mà không lưu transfer thành transaction.

### BR-CATEGORY-001 — Danh mục tùy chỉnh và cây một cấp

- **Module:** Category Management
- **Mô tả:** Người dùng thêm/sửa/xóa danh mục; hỗ trợ danh mục cha và con tối đa một cấp. Transaction có thể gắn vào cả cha hoặc con.
- **Điều kiện:** Người dùng phân loại giao dịch.
- **Kết quả mong muốn:** Danh mục cha có thể dùng như nhóm và cũng có thể nhận giao dịch trực tiếp.
- **Edge cases:** Cha và con phải cùng loại.
- **Acceptance criteria:** Có thể tạo cha/con một cấp; không tạo cấp sâu hơn; chọn được cả cha và con cho giao dịch.
- **Trạng thái:** Confirmed.
- **AS-IS/GAP:** Source hỗ trợ cây một cấp và yêu cầu cha/con cùng loại. Picker hiện không cho chọn cha nếu cha có con; khác với mục tiêu.

### BR-CATEGORY-002 — Xóa danh mục đã dùng chuyển giao dịch cùng loại

- **Module:** Category Management
- **Mô tả:** Trước khi xóa danh mục có transaction, chuyển các transaction đó sang danh mục khác cùng loại.
- **Điều kiện:** Danh mục có ít nhất một transaction.
- **Kết quả mong muốn:** Transaction vẫn có category hợp lệ và lịch sử không bị xóa.
- **Edge cases:** Không xóa category cha khi còn category con; xóa category sẽ xóa budget gắn với category đó.
- **Acceptance criteria:** Không xóa category đã dùng nếu chưa chọn category đích cùng loại; sau khi chuyển, transaction vẫn còn.
- **Trạng thái:** Confirmed.
- **AS-IS/GAP:** Source chặn xóa category cha còn con; ngân sách tham chiếu category có thể bị xóa theo cascade.

### BR-CATEGORY-003 — Không đổi loại danh mục đã sử dụng; đổi tên áp dụng lịch sử

- **Module:** Category Management
- **Mô tả:** Category đã có transaction không được đổi loại; có thể sửa tên/icon. Đổi tên áp dụng cho các transaction cũ và mới.
- **Điều kiện:** Người dùng sửa category.
- **Kết quả mong muốn:** Lịch sử không bị diễn giải lại từ income sang expense hoặc ngược lại; đổi tên chỉ thay cách hiển thị danh mục đó.
- **Edge cases:** Đổi tên có thể làm tên mới xuất hiện trên các báo cáo lịch sử.
- **Acceptance criteria:** Từ chối đổi type nếu category đã được dùng; rename hiển thị tên mới trên transaction lịch sử.
- **Trạng thái:** Confirmed.
- **AS-IS/GAP:** Source repository cho phép cập nhật category; chưa thể hiện chặn đổi type dựa trên transaction.

### BR-BUDGET-001 — Lọc ngân sách theo tháng và năm đã chọn

- **Module:** Budget Management
- **Mô tả:** Danh sách và tổng hạn mức chỉ dùng ngân sách có ngày bắt đầu và kết thúc cùng thuộc tháng, năm đang xem. Mỗi tháng có thể đặt hạn mức riêng cho cùng một danh mục.
- **Khi chỉnh sửa:** Mức và danh mục mới chỉ áp dụng cho tháng của ngân sách đang mở. Phiên bản lưu ở tháng khác không tự tạo ngân sách cho tháng đó.
- **Ví dụ:** Tháng 5 có ngân sách ăn uống 500.000đ. Tháng 6 chưa lập ngân sách thì danh sách tháng 6 trống. Sau khi đặt 700.000đ cho tháng 6, tháng 5 vẫn hiển thị 500.000đ.
- **Dữ liệu cũ:** Giữ nguyên các kỳ kéo dài qua nhiều tháng trong cơ sở dữ liệu. Bộ lọc theo tháng bỏ qua các kỳ này theo cách xử lý trên `main`.

### BR-BUDGET-002 — Ngân sách chỉ tính expense; danh mục cha bao gồm con

- **Module:** Budget Management
- **Mô tả:** Ngân sách chỉ áp dụng cho category `expense`. Ngân sách cha tính transaction gắn trực tiếp vào cha và các con. Không cho tạo ngân sách cha và con cùng tháng.
- **Điều kiện:** Tính số đã dùng hoặc tạo ngân sách.
- **Kết quả mong muốn:** Vay/cho vay/hoàn trả/transfer không bị tính vào ngân sách chi tiêu; không có ngân sách chồng lấn theo cây cha/con.
- **Edge cases:** Nhiều ngân sách cho các category không có quan hệ cha/con vẫn được phép.
- **Acceptance criteria:** Expense ở category con tăng mức đã dùng của ngân sách cha; khoản `loan` không tăng ngân sách; từ chối tạo ngân sách con nếu ngân sách cha cùng tháng đang có và ngược lại.
- **Trạng thái:** Confirmed.
- **AS-IS/GAP:** Ứng dụng chỉ tính expense trực tiếp và thuộc danh mục con. Khi tạo hoặc sửa, ứng dụng kiểm tra trùng danh mục và chồng lấn cha/con trong tháng được chọn.

### BR-BUDGET-003 — Vượt ngân sách không chặn giao dịch

- **Module:** Budget Management
- **Mô tả:** App cho phép ghi chi phí vượt mức và hiển thị trạng thái/mức vượt.
- **Điều kiện:** Transaction expense khiến tổng đã dùng cao hơn ngân sách.
- **Kết quả mong muốn:** Transaction được lưu; app hiển thị mức đã vượt.
- **Edge cases:** Không áp dụng cho loan/transfer vì chúng không được tính vào ngân sách.
- **Acceptance criteria:** Với ngân sách 1.000.000đ và tổng chi sau giao dịch là 1.100.000đ, transaction được lưu và app báo vượt 100.000đ.
- **Trạng thái:** Confirmed.
- **AS-IS/GAP:** Dashboard hiện có hiển thị vượt ngân sách; transaction flow không kiểm tra hoặc chặn việc vượt.

### BR-CURRENCY-001 — Chỉ dùng VND, chính xác đến từng đồng

- **Module:** Currency and Money Precision
- **Mô tả:** Giai đoạn thử nghiệm chỉ dùng VND; không làm tròn số tiền.
- **Điều kiện:** Nhập, lưu hoặc hiển thị tiền.
- **Kết quả mong muốn:** Giữ chính xác số tiền nguyên VND, kể cả giá trị không tròn nghìn.
- **Edge cases:** Không hỗ trợ số thập phân hoặc quy đổi currency trong giai đoạn hiện tại.
- **Acceptance criteria:** Ghi 1.234.567đ thì lưu và hiển thị đúng 1.234.567đ.
- **Trạng thái:** Confirmed.
- **AS-IS/GAP:** Source dùng integer và định dạng VND; lựa chọn currency trong form không được lưu theo ví.

### BR-DASHBOARD-001 — Báo cáo tháng phản ánh đúng nghiệp vụ

- **Module:** Dashboard and Financial Reports
- **Mô tả:** Dashboard hiển thị chi tiêu theo danh mục tháng được chọn, tổng thu/chi theo tháng và tóm tắt so sánh chi tiêu đến cùng ngày với tháng trước kèm tiến độ ngân sách.
- **Điều kiện:** Có transaction hoặc budget tương ứng.
- **Kết quả mong muốn:** Thu/chi chỉ gồm nghiệp vụ income/expense thực. Biểu đồ danh mục hiển thị tổng cha bao gồm con; khi mở cha, hiển thị phần gắn trực tiếp vào cha riêng và các danh mục con.
- **Edge cases:** Tổng danh mục cha và các con không xuất hiện đồng thời trong cùng chart tổng quan để tránh cộng trùng; transaction gắn trực tiếp vào cha vẫn phải thấy ở drill-down.
- **Acceptance criteria:** Vay/cho vay/hoàn trả/transfer không làm thay đổi tổng thu/chi; chi trong category con đóng góp vào tổng cha; drill-down hiển thị đủ khoản trực tiếp và khoản ở con.
- **Trạng thái:** Confirmed.
- **AS-IS/GAP:** Source có các thẻ và chart tương ứng, nhưng chart phân loại hiện nhóm theo category được gắn trực tiếp. Cách roll-up cây danh mục chưa được triển khai như mục tiêu.

### BR-DATA-001 — Dữ liệu thuộc người dùng, lưu cục bộ và offline

- **Module:** Data Ownership and Offline Behavior
- **Mô tả:** Người dùng sở hữu dữ liệu và có thể xem/sửa/xóa dữ liệu trong app. Giai đoạn hiện tại chỉ cần offline; chấp nhận dữ liệu nằm trên thiết bị và có thể mất khi thiết bị mất/đổi.
- **Điều kiện:** Sử dụng sản phẩm thử nghiệm hiện tại.
- **Kết quả mong muốn:** Không yêu cầu kết nối mạng hoặc tài khoản để dùng nghiệp vụ; không tự xóa dữ liệu khi đóng phiên.
- **Edge cases:** Dữ liệu không tự khôi phục khi mất thiết bị.
- **Acceptance criteria:** Nghiệp vụ tài chính hoạt động khi không có Internet; dữ liệu local còn nguyên sau khi đóng và mở lại app trên cùng thiết bị.
- **Trạng thái:** Confirmed.
- **AS-IS/GAP:** Business data dùng Drift/SQLite; source hiện có Google Auth. Schema wallet/category/transaction/budget không có userId.

### BR-SYNC-001 — Chưa cần cloud sync

- **Module:** Cloud Synchronization
- **Mô tả:** Không yêu cầu đồng bộ cloud trong giai đoạn hiện tại; có thể xem xét sau.
- **Điều kiện:** Phạm vi thử nghiệm hiện tại.
- **Kết quả mong muốn:** Không cần xử lý xung đột hoặc đồng bộ giữa thiết bị.
- **Edge cases:** Nếu mở rộng nhiều thiết bị/người dùng, cần phỏng vấn lại.
- **Acceptance criteria:** Không tuyên bố dữ liệu được đồng bộ cloud trong sản phẩm hiện tại.
- **Trạng thái:** Confirmed.
- **AS-IS/GAP:** Firestore có trong dependencies và được khởi tạo/đăng ký DI theo Project Discovery; chưa thấy luồng sync trong repository nghiệp vụ. Cloud sync chưa phải yêu cầu TO-BE.

### BR-BACKUP-001 — Sao lưu và khôi phục thủ công

- Người dùng có thể lưu hoặc chia sẻ file JSON .mywallet khi chưa đăng nhập. File không có mật khẩu và không mã hóa. Cảnh báo người dùng trước khi xuất.
- Sao lưu tám nhóm dữ liệu tài chính cùng ID, liên kết, mốc thời gian và số dư. Loại trừ tài khoản, token, cache và số liệu dashboard tính lại được.
- Kiểm tra phiên bản, checksum, kiểu dữ liệu, khóa, quan hệ và giá trị nghiệp vụ trước khi hiển thị bản xem trước. Chỉ khôi phục sau khi người dùng xác nhận thay thế toàn bộ. Không gộp dữ liệu.
- Trước khi thay thế, ghi một bản dự phòng cục bộ. Nếu ghi thất bại, dừng khôi phục. Nếu lỗi trong transaction, rollback toàn bộ. Giữ nguyên số dư, không chạy lại các nghiệp vụ cộng trừ.
- Mỗi lần thay thế ghi đè bản dự phòng trước. Có thể xem trước và khôi phục bản dự phòng bằng cùng quy trình.
- Phase 9 chưa có đồng bộ cloud, sao lưu tự động hoặc mã hóa.

## Nghiệp vụ tương lai

Savings goals và theo dõi tiến độ tiết kiệm được ghi nhận là hướng tương lai trong Project Context, chưa thuộc phạm vi thử nghiệm hiện tại. Chưa có Business Rule TO-BE cho module này.

## Nghiệp vụ đã xác nhận

- Chỉ một người dùng ban đầu; chưa cần authentication hoặc user profile.
- Nhiều ví, loại ví do người dùng đặt; số dư đầu 0, có thể âm.
- Lưu trữ ví đã ngừng dùng để giữ lịch sử; transfer giữa ví không tạo transaction.
- Transaction cần số tiền, loại, category, wallet; category/ví có thể điền sẵn; note optional; nhập ngày cũ được phép.
- Income, expense, debt và loan có ý nghĩa riêng; từng khoản vay/cho vay theo dõi riêng, không tính gốc hoàn trả vào thu/chi.
- Category tùy chỉnh, một cấp cha/con; transaction được gắn vào cha hoặc con.
- Mỗi tháng có ngân sách riêng. Vượt mức thì cảnh báo nhưng vẫn cho phép ghi giao dịch.
- Currency là VND, chính xác đến từng đồng.
- Dashboard hiển thị báo cáo theo tháng và tổng hợp cây category, không cộng trùng.
- Dữ liệu offline/local; hỗ trợ backup/restore thủ công, chưa cần cloud sync.

## Open Questions

Không còn câu hỏi nghiệp vụ trong 7 quyết định discovery đã được hỏi. Các điểm thiết kế còn mở (ví dụ biểu diễn adjustment và ánh xạ khoản vay lịch sử) được ghi trong [kế hoạch triển khai](IMPLEMENTATION_PLAN.md); chúng không thay đổi các business rule đã xác nhận.

## Mâu thuẫn và GAP chính với source

- Google sign-in hiện có, trong khi TO-BE không yêu cầu authentication.
- Wallet yêu cầu nhập balance ban đầu; TO-BE bắt đầu từ 0.
- Wallet hiện chưa lưu loại ví; UI chỉnh balance không chấp nhận số âm.
- Các giao dịch vay hoặc cho vay cũ chưa có hồ sơ riêng vẫn cần đối chiếu trước khi liên kết với lịch sử thanh toán.
- Category picker hiện không cho transaction gắn vào cha có con; mục tiêu cho phép.
- Dashboard category chart chưa tổng hợp cây cha/con như mục tiêu.
- VND được định dạng nhưng currency chọn trong wallet form không được lưu.
- Firestore có khởi tạo/DI nhưng không có sync nghiệp vụ; backup/restore dùng file cục bộ.
