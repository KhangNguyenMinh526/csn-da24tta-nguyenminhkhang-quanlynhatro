# Hướng dẫn cài đặt CSDL Quản lý nhà trọ sinh viên

Thư mục này chứa tập tin cài đặt CSDL `[QLPT-CSN]`. Mã nguồn SQL và dữ liệu mẫu nằm ở `src/database/`; dữ liệu mẫu (mốc ngày 20/11/2026) cho ra đúng các kết quả đã trình bày trong Chương 4 của báo cáo.

## Yêu cầu
- Microsoft SQL Server 2019 trở lên (bản Express hoặc Developer): https://www.microsoft.com/sql-server/sql-server-downloads
- SQL Server Management Studio (SSMS): https://learn.microsoft.com/sql/ssms/download-sql-server-management-studio-ssms
- Đã kiểm thử trên SQL Server 2022.

## Sơ đồ triển khai
```
SSMS / sqlcmd  ──(Windows Authentication)──>  SQL Server  ──>  CSDL [QLPT-CSN]
                                                                 12 bảng, 16 chỉ mục, 5 trigger,
                                                                 view vw_HoaDon, 7 thủ tục
```

## Cách 1: chạy tự động bằng `cai_dat.bat`
Mở Command Prompt tại thư mục `setup` và chạy:
```bat
cai_dat.bat                 :: server mặc định localhost
cai_dat.bat .\SQLEXPRESS    :: hoặc chỉ định tên server
```
Script tạo CSDL (collation `Vietnamese_CI_AS`) rồi chạy lần lượt 3 file trong `src/database/`. Nếu CSDL đã tồn tại, script dừng lại; khi đó xóa bằng `DROP DATABASE [QLPT-CSN]` rồi chạy lại.

## Cách 2: chạy thủ công trong SSMS
1. Tạo CSDL:
   ```sql
   CREATE DATABASE [QLPT-CSN] COLLATE Vietnamese_CI_AS;
   ```
2. Mở từng file bằng **File > Open** (không copy, dán để tránh lỗi ký tự BOM) và nhấn F5 theo thứ tự:
   1. `src/database/CautrucBang.sql`: bảng, ràng buộc, chỉ mục, trigger, view
   2. `src/database/du_lieu_mau_20-11.sql`: dữ liệu mẫu
   3. `src/database/thu_tuc_luu_tru_va_truy_van_nghiep_vu.sql`: 7 thủ tục nghiệp vụ và khối thử nghiệm
3. Chạy thử: mở `src/database/demo_25_cau.sql`, bôi đen từng câu rồi nhấn F5. Câu 19 đến 25 được bọc trong `BEGIN TRAN ... ROLLBACK` nên dữ liệu mẫu không bị thay đổi.
