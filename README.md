# CSN-DA24TTA - Nguyễn Minh Khang - Quản Lý Nhà Trọ Sinh Viên (SQL Server)

## Đề tài: Xây dựng cơ sở dữ liệu quản lý Nhà trọ sinh viên và viết các câu truy vấn minh họa
![Badge](https://img.shields.io/badge/Status-Ho%C3%A0n%20th%C3%A0nh%20(Tu%E1%BA%A7n%204)-brightgreen) ![SQL Server](https://img.shields.io/badge/SQL%20Server-CC2927?style=flat&logo=microsoftsqlserver&logoColor=white) ![T-SQL](https://img.shields.io/badge/T--SQL-0078D4?style=flat&logo=databricks&logoColor=white)

## 1. THÔNG TIN TÁC GIẢ
- **Giảng viên hướng dẫn:** ThS. Võ Thành C

- **Sinh viên thực hiện:** Nguyễn Minh Khang
- **Mã số sinh viên:** 110124083
- **Mã lớp:** DA24TTA
- **Email:** 110124083@st.tvu.edu.vn
- **Điện thoại:** 0342459023

---

## 2. GIỚI THIỆU ĐỒ ÁN & CHỨC NĂNG CHÍNH
### **Mô tả ngắn:**

Đồ án xây dựng cơ sở dữ liệu quan hệ phục vụ quản lý nhà trọ sinh viên trên địa bàn tỉnh Vĩnh Long: chủ trọ, nhà trọ, phòng trọ, sinh viên thuê trọ, hợp đồng thuê, hóa đơn điện nước hằng tháng và công nợ. Kèm theo là bộ câu truy vấn SQL minh họa cho tra cứu, xử lý nghiệp vụ và thống kê.

### **Các chức năng chính (theo yêu cầu quản lý đã phân tích ở tuần 1):**
- Quản lý chủ trọ và nhà trọ: một chủ trọ có nhiều nhà trọ, theo dõi trạng thái hoạt động, bảng giá điện/nước có lịch sử thay đổi.

- Quản lý phòng trọ: loại phòng (có gác, có máy lạnh), diện tích, sức chứa, giá thuê, trạng thái (Còn trống / Đang được thuê / Đang sửa chữa).
- Quản lý sinh viên thuê trọ: thông tin cá nhân, trường đang học, trạng thái đăng ký tạm trú.
- Hợp đồng thuê: người đại diện đứng tên, ở ghép (không vượt sức chứa), gia hạn, chuyển phòng, thanh lý và hoàn cọc, lưu lịch sử thuê.
- Hóa đơn hằng tháng: chốt chỉ số điện/nước, tính tiền phòng + điện + nước + dịch vụ (rác, giữ xe, ...).
- Thanh toán & công nợ: thanh toán nhiều lần, trạng thái Chưa thanh toán / Đã thanh toán / Thanh toán một phần.
- Tra cứu: phòng trống theo khu vực, khoảng giá, diện tích, loại phòng; sinh viên đang ở đâu; hợp đồng sắp hết hạn.
- Thống kê: số phòng theo trạng thái, số sinh viên theo trường/quê quán, điện nước tiêu thụ, doanh thu theo tháng/năm, danh sách nợ quá hạn.
- Tài khoản & phân quyền (phục vụ web demo): đăng nhập theo 3 vai trò Quản trị viên / Chủ trọ / Sinh viên; chủ trọ chỉ thấy dữ liệu nhà trọ của mình, sinh viên chỉ thấy hợp đồng và hóa đơn của mình.

### **Thiết kế dữ liệu (đã chuẩn hóa ở tuần 2):**
ERD gồm 11 thực thể và 13 mối quan hệ; chuyển sang mô hình quan hệ được 12 bảng:

| # | Bảng | Ý nghĩa |
|---|------|---------|
| 1 | `Chu_nha_tro` | Chủ nhà trọ |
| 2 | `Phuong_xa` | Danh mục phường/xã tại Vĩnh Long |
| 3 | `Nha_tro` | Nhà trọ (khu trọ) |
| 4 | `Bang_gia` | Đơn giá điện, nước và phí dịch vụ theo thời gian của từng nhà trọ |
| 5 | `Loai_phong` | Loại phòng (có gác, có máy lạnh, có nội thất) |
| 6 | `Phong_tro` | Phòng trọ |
| 7 | `Sinh_vien` | Sinh viên (khách thuê) |
| 8 | `Hop_dong_thue` | Hợp đồng thuê phòng |
| 9 | `Chi_tiet_o_ghep` | Sinh viên lưu trú theo hợp đồng (đại diện / ở ghép), tách từ quan hệ n–n |
| 10 | `Hoa_don` | Hóa đơn theo kỳ |
| 11 | `Thanh_toan` | Các lần thanh toán của hóa đơn |
| 12 | `Tai_khoan` | Tài khoản đăng nhập web, phân quyền Quản trị viên / Chủ trọ / Sinh viên (bổ sung tuần 2) |

**Thay đổi so với tuần 1:** bỏ hai bảng `Dich_vu` và `Chi_tiet_dich_vu`, phí dịch vụ được gộp vào `Bang_gia` (VNĐ/phòng/tháng) và `Hoa_don.tienDichVu` lấy theo bảng giá; các cột theo dõi số tiền đã trả / còn nợ được bỏ khỏi `Hoa_don`, sẽ tính qua view; bổ sung bảng `Tai_khoan`.

**Bảng `Tai_khoan` (bổ sung tuần 2):** `Tai_khoan(maTaiKhoan, tenDangNhap, matKhauHash, vaiTro, trangThai, ngayTao, maChuTro, maSv)`
- `tenDangNhap` duy nhất; mật khẩu chỉ lưu dạng băm (`matKhauHash`), tối thiểu 8 ký tự khi nhập.
- `vaiTro` ∈ {Quản trị viên, Chủ trọ, Sinh viên}; `trangThai` ∈ {Hoạt động, Bị khóa}.
- `maChuTro` → `Chu_nha_tro`, `maSv` → `Sinh_vien` (cho phép NULL, duy nhất khi khác NULL): quan hệ 1–1, mỗi chủ trọ / sinh viên có tối đa một tài khoản. Vai trò phải khớp với khóa liên kết (Quản trị viên thì cả hai NULL).
- Phụ thuộc hàm: `maTaiKhoan` → các thuộc tính còn lại; `tenDangNhap` → `maTaiKhoan`; `maChuTro` → `maTaiKhoan`, `maSv` → `maTaiKhoan` (khi khác NULL). Đạt BCNF.

**Chuẩn hóa:** 11/12 bảng đạt BCNF. Riêng `Hoa_don` đạt 3NF: các cột đơn giá, tiền điện/nước/phòng/dịch vụ được chụp tại thời điểm lập hóa đơn và giữ lại có chủ đích để bảo toàn lịch sử giá khi bảng giá thay đổi.

Chi tiết thuộc tính, kiểu dữ liệu, 13 mối quan hệ, các ràng buộc toàn vẹn, lược đồ quan hệ và chuẩn hóa: xem Chương 3 của báo cáo `thesis/doc/BaoCaoCSN-NguyenMinhKhang-110124083-DA24TTA.docx`.

---

## 3. CÔNG NGHỆ SỬ DỤNG
- Microsoft SQL Server (2019 trở lên) + SQL Server Management Studio (SSMS)

- T-SQL: bảng, khóa chính/ngoại, CHECK, UNIQUE, view, stored procedure, trigger
- Công cụ vẽ ERD: draw.io, Mermaid (tuần 2)
- Script SQL chạy trên SSMS, đã kiểm thử trên SQL Server 2022 (tuần 3)

**Cấu trúc thư mục chính:**
```
.
├── setup/                                                # Cài đặt CSDL
│   ├── cai_dat.bat                                       # Tạo CSDL và chạy lần lượt các script trong src/database (sqlcmd)
│   └── HUONG_DAN_CAI_DAT (DOC TRUOC KHI CAI DAT).md      # Yêu cầu, sơ đồ triển khai, hướng dẫn cài đặt bằng SSMS
├── src/
│   └── database/                                         # Mã nguồn SQL Server và dữ liệu thử nghiệm
│       ├── CautrucBang.sql                               # Cấu trúc bảng: khóa, ràng buộc, index, trigger, view
│       ├── du_lieu_mau_20-11.sql                         # Dữ liệu mẫu (khớp kết quả trong báo cáo)
│       ├── thu_tuc_luu_tru_va_truy_van_nghiep_vu.sql     # 7 stored procedure nghiệp vụ + khối thử nghiệm
│       └── demo_25_cau.sql                               # 25 câu truy vấn demo, khớp Chương 4 báo cáo
├── progress-report/                                      # Báo cáo tiến độ
│   ├── 110124083_NguyenMinhKhang_BaoCaoTienDoTuan1.docx  # Báo cáo tiến độ tuần 1
│   ├── 110124083_NguyenMinhKhang_BaoCaoTienDoTuan2.docx  # Báo cáo tiến độ tuần 2
│   ├── 110124083_NguyenMinhKhang_BaoCaoTienDoTuan3.docx  # Báo cáo tiến độ tuần 3
│   └── 110124083_NguyenMinhKhang_BaoCaoTienDoTuan4.docx  # Báo cáo tiến độ tuần 4
├── thesis/                                               # Tài liệu văn bản của đồ án
│   ├── doc/                                              # Tài liệu dạng .docx
│   │   ├── BaoCaoCSN-NguyenMinhKhang-110124083-DA24TTA.docx  # Báo cáo đồ án hoàn chỉnh
│   │   ├── Danh_sach_truy_van.docx                       # 25 câu truy vấn minh họa kèm câu lệnh SQL (tuần 4)
│   │   └── hinh-anh/                                     # Hình dùng trong báo cáo
│   │       ├── ERD.png                                   # Sơ đồ ERD dùng trong báo cáo
│   │       ├── SoDoVatLy.png                             # Sơ đồ mô hình vật lý
│   │       └── Lược đồ csdl.png                          # Lược đồ CSDL trên SQL Server
│   └── abs/                                              # Báo cáo trình bày (slide, poster)
│       ├── Slide.pptx                                    # Slide bảo vệ đồ án
│       ├── Slide.pdf                                     # Slide bảo vệ đồ án (bản PDF)
│       └── Poster.pdf                                    # Poster giới thiệu đồ án
└── README.md                                             # Giới thiệu đồ án
```

---

## 4. TIẾN ĐỘ THỰC HIỆN 📅
| Tuần | Thời gian | Nội dung | Trạng thái |
|------|-----------|----------|------------|
| 1 | 12/10/2026 – 18/10/2026 | Tìm hiểu, phân tích nghiệp vụ quản lý nhà trọ; xác định thực thể, thuộc tính và mối quan hệ | ✅ Hoàn thành |
| 2 | 02/11/2026 – 08/11/2026 | Xây dựng ERD và mô hình quan hệ; chuẩn hóa và hoàn thiện thiết kế các bảng | ✅ Hoàn thành |
| 3 | 23/11/2026 – 29/11/2026 | Tạo CSDL, bảng, ràng buộc, nạp dữ liệu mẫu; viết truy vấn cơ bản, nghiệp vụ, thống kê; kiểm thử | ✅ Hoàn thành |
| 4 | 14/12/2026 – 20/12/2026 | Hoàn thiện báo cáo và chuẩn bị trình bày | ✅ Hoàn thành |

### Kết quả tuần 1
- Phân tích xong yêu cầu quản lý: nhà trọ, phòng trọ, sinh viên, hợp đồng thuê, hóa đơn – thanh toán, tra cứu và thống kê.
- Xác định 13 bảng (10 thực thể chính và 3 bảng trung gian/chi tiết) cùng thuộc tính, kiểu dữ liệu, khóa.
- Xác định 9 mối quan hệ (2 quan hệ n–n tách thành bảng trung gian `Chi_tiet_o_ghep`, `Chi_tiet_dich_vu`).
- Xác định các ràng buộc toàn vẹn: khóa, tham chiếu, miền giá trị, ràng buộc liên thuộc tính (chu kỳ hóa đơn, chỉ số điện nước, thanh toán, vòng đời hợp đồng).

### Kết quả tuần 2
- Xây dựng xong ERD gồm 11 thực thể và 13 mối quan hệ (10 quan hệ 1–n, 1 quan hệ n–n, 2 quan hệ 1–1), vẽ theo hai ký pháp crow's foot và Chen.
- Chuyển ERD sang mô hình quan hệ gồm 12 bảng; quan hệ n–n giữa sinh viên và hợp đồng tách thành bảng `Chi_tiet_o_ghep`.
- Gộp phí dịch vụ vào `Bang_gia`, bỏ hai bảng `Dich_vu` và `Chi_tiet_dich_vu`.
- Bổ sung bảng `Tai_khoan` phục vụ đăng nhập và phân quyền 3 vai trò cho web demo.
- Chuẩn hóa: xác định phụ thuộc hàm từng bảng, kiểm tra 1NF → 2NF → 3NF → BCNF; 11/12 bảng đạt BCNF, `Hoa_don` đạt 3NF (giữ thuộc tính dẫn xuất có chủ đích để lưu lịch sử giá).
- Hoàn thiện mô tả thực thể, mối quan hệ và các ràng buộc toàn vẹn (RB1–RB56).

### Kết quả tuần 3
- Tạo CSDL `QLPT-CSN` gồm 12 bảng với khóa chính, khóa ngoại (`ON DELETE NO ACTION`), CHECK, UNIQUE, DEFAULT và cột tính toán (`dienTich`, `hanThanhToan`, `tongTienHoaDon`).
- Cài các ràng buộc mà CHECK/UNIQUE thường không làm được:
  - Index lọc (filtered unique index): mỗi nhà trọ một bảng giá hiện hành, mỗi phòng một hợp đồng đang hiệu lực, mỗi sinh viên chỉ đang ở một nơi, mỗi hợp đồng một người đại diện, mỗi chủ trọ / sinh viên tối đa một tài khoản.
  - 5 trigger: khoảng áp dụng bảng giá không chồng nhau (RB9), khóa đơn giá đã dùng cho hóa đơn (RB7), tổng thanh toán không vượt tổng hóa đơn (RB43), ngày ở và sức chứa phòng (RB55, RB56), người đại diện khớp hợp đồng (RB29).
- View `vw_HoaDon`: số đã thanh toán, còn nợ, trạng thái thanh toán và cờ quá hạn của từng hóa đơn.
- Index phục vụ truy vấn: index khóa ngoại, `IX_PhongTro_DienTich`, `IX_HoaDon_HanTT`, covering index `IX_ThanhToan_HoaDon (maHoaDon) INCLUDE (soTien)`.
- Dữ liệu mẫu: 6 phường/xã, 4 chủ trọ, 6 nhà trọ, 8 bảng giá, 22 phòng, 22 sinh viên, 11 hợp đồng, 22 lượt lưu trú, 76 hóa đơn, 82 lần thanh toán, 11 tài khoản; bao quát các tình huống lịch sử giá, gia hạn, thanh lý giữa kỳ, chuyển phòng, người ở ghép rời đi, nợ quá hạn.
- Bộ câu truy vấn theo 5 mức, có ghi chú index được sử dụng:
  - Mức 1 (câu 1–8): truy vấn cơ bản một bảng.
  - Mức 2 (câu 9–16): kết nối nhiều bảng.
  - Mức 3 (câu 17–24): thống kê với GROUP BY, CTE.
  - Mức 4 (câu 25–27): trạng thái thanh toán, báo cáo nợ quá hạn, tổng nợ theo sinh viên / nhà trọ trên `vw_HoaDon`.
  - Mức 5 (câu 28–34): 7 stored procedure có transaction: `sp_LapHopDong`, `sp_ThemNguoiOGhep`, `sp_GiaHanHopDong`, `sp_LapHoaDon`, `sp_GhiNhanThanhToan`, `sp_ThanhLyHopDong`, `sp_ChuyenPhong`.
- Kiểm thử: chạy toàn bộ script trên SQL Server; mỗi thủ tục có khối thử nghiệm cả trường hợp đúng và trường hợp vi phạm ràng buộc (bọc trong `BEGIN TRAN ... ROLLBACK`).
- Điều chỉnh thiết kế: `Hop_dong_thue.ngayHetHopDongDuKien` chuyển sang bắt buộc (NOT NULL), mặc định ngày bắt đầu + 1 năm do thủ tục lập hợp đồng điền.

### Kết quả tuần 4
- Hoàn thành báo cáo đồ án `thesis/doc/BaoCaoCSN-NguyenMinhKhang-110124083-DA24TTA.docx` gồm 5 chương (tổng quan, cơ sở lý thuyết, hiện thực hóa nghiên cứu, kết quả nghiên cứu, kết luận và hướng phát triển) cùng phụ lục mã nguồn thủ tục và trigger.
- Chốt bộ 25 câu truy vấn minh họa dùng để demo, chia 5 nhóm: tra cứu, kết nối nhiều bảng, thống kê, công nợ trên `vw_HoaDon`, 7 thủ tục nghiệp vụ có transaction (câu 19 đến 25). `Danh_sach_truy_van.docx` đã cập nhật theo đúng số câu trong báo cáo.
- Bổ sung thiết kế chỉ mục: 16 chỉ mục không cụm, gồm 10 chỉ mục phục vụ truy vấn và 6 chỉ mục duy nhất có lọc bảo đảm ràng buộc (RB10, RB28, RB29, RB51, RB53).
- Đánh giá chỉ mục trên 300.000 dòng thử nghiệm: dùng `IX_PhongTro_DienTich` giảm số trang đọc từ 3.800 xuống 358 (hơn 10 lần), thời gian CPU giảm khoảng 3 lần.
- Kiểm thử các ràng buộc toàn vẹn quan trọng và ghi kết quả vào báo cáo.
- Hoàn thành slide trình bày bảo vệ đồ án.

---

## 5. HƯỚNG DẪN CÀI ĐẶT (Installation Guide) ⚙️

### Yêu cầu
- Microsoft SQL Server 2019+ (Express hoặc Developer)
- SQL Server Management Studio (SSMS)

### Các bước cài đặt
1. Clone repository:
```bash
git clone https://github.com/KhangNguyenMinh526/csn-da24tta-nguyenminhkhang-quanlynhatro.git
cd csn-da24tta-nguyenminhkhang-quanlynhatro
```

2. Cách nhanh: chạy `setup\cai_dat.bat` (cần `sqlcmd`, xem `setup/HUONG_DAN_CAI_DAT (DOC TRUOC KHI CAI DAT).md`), rồi chuyển sang bước 4. Hoặc làm thủ công như sau.

   Trong SSMS, tạo CSDL (collation tiếng Việt):
```sql
CREATE DATABASE [QLPT-CSN] COLLATE Vietnamese_CI_AS;
```

3. Mở từng file bằng **File → Open** (không copy–dán, tránh lỗi ký tự BOM ở đầu file) và chạy lần lượt:
```
src/database/CautrucBang.sql                 -- bảng, ràng buộc, index, trigger, view
src/database/du_lieu_mau_20-11.sql           -- dữ liệu mẫu
src/database/thu_tuc_luu_tru_va_truy_van_nghiep_vu.sql -- stored procedure Mức 5
src/database/demo_25_cau.sql                 -- 25 câu truy vấn demo (bôi đen từng câu rồi F5)
```
Khi tạo lại từ đầu thì xóa CSDL (`DROP DATABASE [QLPT-CSN]`) rồi làm lại từ bước 2.

4. Chạy thử: các khối thử nghiệm ở cuối file `thu_tuc_luu_tru_va_truy_van_nghiep_vu.sql` được bọc trong `BEGIN TRAN ... ROLLBACK`, bôi đen từng khối rồi nhấn F5; chạy xong dữ liệu mẫu trở về như cũ. Ví dụ:
```sql
EXEC sp_LapHoaDon 'HD011', 1095, 212;
SELECT * FROM vw_HoaDon WHERE laQuaHan = 1;
```
