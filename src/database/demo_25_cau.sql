/* =====================================================================
   DEMO 25 CÂU TRUY VẤN - CSDL Quản lý nhà trọ sinh viên
   Đồ án CSN - Nguyễn Minh Khang - 110124083 - DA24TTA
   Số thứ tự và câu lệnh khớp với Chương 4 của báo cáo
   (BaoCaoCSN-NguyenMinhKhang.docx) và Danh_sach_truy_van.docx.

   Chạy SAU: CautrucBang.sql (bảng, trigger, view vw_HoaDon)
             -> du_lieu_mau_20-11.sql
             -> thu_tuc_luu_tru_va_truy_van_nghiep_vu.sql (7 thủ tục)
   Cách dùng khi thuyết trình: bôi đen khối của câu cần chạy rồi F5.
   Tìm nhanh bằng Ctrl+F: "Câu 10." ...
   Câu 19 - 25 bọc trong BEGIN TRAN ... ROLLBACK: chạy bao nhiêu lần
   dữ liệu mẫu cũng không đổi. Lỡ làm hỏng dữ liệu thì chạy lại
   du_lieu_mau_20-11.sql.
   Mốc ngày của dữ liệu mẫu: 20/11/2026 (biến @homNay ở câu 8).
   Câu 17, 18 dùng cờ laQuaHan tính theo GETDATE() nên kết quả
   phụ thuộc ngày chạy.
   ===================================================================== */
USE [QLPT-CSN];
GO


/* =====================================================================
   NHÓM 1 - TRUY VẤN CƠ BẢN TRÊN MỘT BẢNG (câu 1 - 4)
   ===================================================================== */

-- Câu 1. Danh sách nhà trọ đang hoạt động
SELECT maNhaTro, tenTro, soNhaDuong, maPhuongXa, maChuTro
FROM Nha_tro
WHERE trangThai = N'Đang hoạt động';
GO

-- Câu 2. Phòng còn trống có giá từ 800.000 đến 1.500.000 đồng
SELECT maPhong, tenPhong, maNhaTro, giaThue, dienTich
FROM Phong_tro
WHERE trangThai = N'Còn trống'
  AND giaThue BETWEEN 800000 AND 1500000
ORDER BY giaThue;
GO

-- Câu 3. Phòng có diện tích trên 15 m²
SELECT maPhong, tenPhong, maNhaTro, chieuDai, chieuRong,
       dienTich, giaThue
FROM Phong_tro
WHERE dienTich > 15
ORDER BY dienTich DESC;
GO

-- Câu 4. Sinh viên chưa đăng ký tạm trú
SELECT maSv, hoTen, soDienThoai, queQuan, truong
FROM Sinh_vien
WHERE trangThaiTamTru = 0
ORDER BY hoTen;
GO


/* =====================================================================
   NHÓM 2 - TRUY VẤN KẾT NỐI NHIỀU BẢNG (câu 5 - 9)
   ===================================================================== */

-- Câu 5. Danh sách nhà trọ theo phường, xã (ví dụ phường Long Châu)
SELECT px.tenPhuongXa, nt.maNhaTro, nt.tenTro,
       nt.soNhaDuong, nt.trangThai
FROM Nha_tro nt
JOIN Phuong_xa px ON px.maPhuongXa = nt.maPhuongXa
WHERE px.tenPhuongXa = N'Long Châu'
ORDER BY nt.tenTro;
GO

-- Câu 6. Phòng trống có gác, có máy lạnh tại một phường, xã
SELECT px.tenPhuongXa, nt.tenTro, p.tenPhong, p.dienTich, p.giaThue
FROM Phong_tro p
JOIN Loai_phong lp ON lp.maLoaiPhong = p.maLoaiPhong
JOIN Nha_tro nt    ON nt.maNhaTro = p.maNhaTro
JOIN Phuong_xa px  ON px.maPhuongXa = nt.maPhuongXa
WHERE p.trangThai = N'Còn trống'
  AND lp.coGac = 1 AND lp.coMayLanh = 1
  AND tenPhuongXa=N'Long Châu'
ORDER BY p.giaThue;
GO

-- Câu 7. Danh sách người đang ở trong một phòng kèm vai trò
SELECT p.tenPhong, sv.maSv, sv.hoTen, og.vaiTro, og.ngayVaoO
FROM Hop_dong_thue hd
JOIN Phong_tro p        ON p.maPhong = hd.maPhong
JOIN Chi_tiet_o_ghep og ON og.maHopDong = hd.maHopDong
JOIN Sinh_vien sv       ON sv.maSv = og.maSv
WHERE hd.maPhong = 'P001'
  AND hd.trangThaiHopDong = N'Đang hiệu lực'
  AND og.ngayRoiDi IS NULL
ORDER BY CASE og.vaiTro WHEN N'Người đại diện thuê phòng'
         THEN 0 ELSE 1 END, og.ngayVaoO;
GO

-- Câu 8. Hợp đồng sắp hết hạn trong tháng tới
DECLARE @homNay date = '2026-11-20';
SELECT hd.maHopDong, nt.tenTro, p.tenPhong,
       sv.hoTen AS nguoiDaiDien, sv.soDienThoai,
       hd.ngayHetHopDongDuKien,
       DATEDIFF(DAY, @homNay, hd.ngayHetHopDongDuKien) AS conLaiNgay
FROM Hop_dong_thue hd
JOIN Phong_tro p  ON p.maPhong = hd.maPhong
JOIN Nha_tro nt   ON nt.maNhaTro = p.maNhaTro
JOIN Sinh_vien sv ON sv.maSv = hd.maSv
WHERE hd.trangThaiHopDong = N'Đang hiệu lực'
  AND hd.ngayHetHopDongDuKien
      BETWEEN @homNay AND DATEADD(MONTH, 1, @homNay)
ORDER BY hd.ngayHetHopDongDuKien;
GO

-- Câu 9. Lịch sử các phòng mà một sinh viên đã từng thuê
SELECT sv.hoTen, hd.maHopDong, nt.tenTro, p.tenPhong, og.vaiTro,
       og.ngayVaoO, og.ngayRoiDi,
       CASE WHEN og.ngayRoiDi IS NULL THEN N'Đang ở'
            ELSE N'Đã rời' END AS tinhTrang
FROM Chi_tiet_o_ghep og
JOIN Sinh_vien sv     ON sv.maSv = og.maSv
JOIN Hop_dong_thue hd ON hd.maHopDong = og.maHopDong
JOIN Phong_tro p      ON p.maPhong = hd.maPhong
JOIN Nha_tro nt       ON nt.maNhaTro = p.maNhaTro
WHERE og.maSv = 'SV008'
ORDER BY og.ngayVaoO;
GO


/* =====================================================================
   NHÓM 3 - GOM NHÓM VÀ THỐNG KÊ (câu 10 - 15)
   ===================================================================== */

-- Câu 10. Thống kê tình trạng phòng của từng nhà trọ
SELECT nt.maNhaTro, nt.tenTro,
  COUNT(p.maPhong) AS tongPhong,
  SUM(CASE WHEN p.trangThai = N'Đang được thuê'
           THEN 1 ELSE 0 END) AS dangThue,
  SUM(CASE WHEN p.trangThai = N'Còn trống'
           THEN 1 ELSE 0 END) AS conTrong,
  SUM(CASE WHEN p.trangThai = N'Đang sửa chữa'
           THEN 1 ELSE 0 END) AS dangSua
FROM Nha_tro nt
LEFT JOIN Phong_tro p ON p.maNhaTro = nt.maNhaTro
GROUP BY nt.maNhaTro, nt.tenTro
ORDER BY nt.maNhaTro;
GO

-- Câu 11. Nhà trọ có nhiều phòng trống nhất
SELECT TOP 1 WITH TIES nt.maNhaTro, nt.tenTro,
       COUNT(*) AS soPhongTrong
FROM Phong_tro p
JOIN Nha_tro nt ON nt.maNhaTro = p.maNhaTro
WHERE p.trangThai = N'Còn trống'
GROUP BY nt.maNhaTro, nt.tenTro
ORDER BY soPhongTrong DESC;
GO

-- Câu 12. Số sinh viên đang ở và số chỗ còn trống của từng phòng
SELECT nt.tenTro, pt.tenPhong, pt.trangThai, pt.sucChuaToiDa,
       COUNT(og.maSv) AS soSvDangO,
       pt.sucChuaToiDa - COUNT(og.maSv) AS conTrongCho
FROM Phong_tro pt
JOIN Nha_tro nt ON pt.maNhaTro = nt.maNhaTro
LEFT JOIN Hop_dong_thue hd ON hd.maPhong = pt.maPhong
     AND hd.trangThaiHopDong = N'Đang hiệu lực'
LEFT JOIN Chi_tiet_o_ghep og ON og.maHopDong = hd.maHopDong
     AND og.ngayRoiDi IS NULL
GROUP BY nt.tenTro, pt.tenPhong, pt.sucChuaToiDa, pt.trangThai
ORDER BY nt.tenTro, pt.tenPhong;
GO

-- Câu 13. Số sinh viên đang thuê trọ theo trường
SELECT sv.truong, COUNT(DISTINCT sv.maSv) AS soSinhVien
FROM Sinh_vien sv
JOIN Chi_tiet_o_ghep og ON og.maSv = sv.maSv
     AND og.ngayRoiDi IS NULL
GROUP BY sv.truong
ORDER BY soSinhVien DESC;
GO

-- Câu 14. Tổng điện, nước tiêu thụ theo nhà trọ, theo quý
WITH HoaDonPhong AS (
  SELECT nt.tenTro, hdn.nam, (hdn.thang - 1) / 3 + 1 AS quy,
         hdn.chiSoDienMoi - hdn.chiSoDienCu AS kwh,
         hdn.chiSoNuocMoi - hdn.chiSoNuocCu AS m3
  FROM Hoa_don hdn
  JOIN Hop_dong_thue hd ON hd.maHopDong = hdn.maHopDong
  JOIN Phong_tro p      ON p.maPhong = hd.maPhong
  JOIN Nha_tro nt       ON nt.maNhaTro = p.maNhaTro
)
SELECT tenTro, nam, quy, SUM(kwh) AS tongKwh, SUM(m3) AS tongM3
FROM HoaDonPhong
GROUP BY tenTro, nam, quy
ORDER BY tenTro, nam, quy;
GO

-- Câu 15. Phòng dùng điện, nước nhiều nhất và ít nhất trong một tháng
DECLARE @thang int = 10, @nam int = 2026;
WITH Thang AS (
  SELECT nt.tenTro, p.tenPhong,
         hdn.chiSoDienMoi - hdn.chiSoDienCu AS kwh,
         hdn.chiSoNuocMoi - hdn.chiSoNuocCu AS m3
  FROM Hoa_don hdn
  JOIN Hop_dong_thue hd ON hd.maHopDong = hdn.maHopDong
  JOIN Phong_tro p      ON p.maPhong = hd.maPhong
  JOIN Nha_tro nt       ON nt.maNhaTro = p.maNhaTro
  WHERE hdn.thang = @thang AND hdn.nam = @nam
)
SELECT N'Điện nhiều nhất' AS loai, tenTro, tenPhong, kwh AS luong
FROM Thang WHERE kwh = (SELECT MAX(kwh) FROM Thang)
UNION ALL
SELECT N'Điện ít nhất', tenTro, tenPhong, kwh
FROM Thang WHERE kwh = (SELECT MIN(kwh) FROM Thang)
UNION ALL
SELECT N'Nước nhiều nhất', tenTro, tenPhong, m3
FROM Thang WHERE m3 = (SELECT MAX(m3) FROM Thang)
UNION ALL
SELECT N'Nước ít nhất', tenTro, tenPhong, m3
FROM Thang WHERE m3 = (SELECT MIN(m3) FROM Thang);
GO


/* =====================================================================
   NHÓM 4 - CÔNG NỢ DÙNG VIEW vw_HoaDon (câu 16 - 18)
   ===================================================================== */

-- Câu 16. Số hóa đơn và tổng nợ theo trạng thái thanh toán
SELECT trangThaiThanhToan, COUNT(*) AS soHoaDon,
       SUM(soTienConNo) AS tongConNo
FROM vw_HoaDon
GROUP BY trangThaiThanhToan;
GO

-- Câu 17. Báo cáo hóa đơn quá hạn kèm số điện thoại để nhắc nợ
SELECT nt.tenTro, p.tenPhong, sv.hoTen AS nguoiDaiDien,
       sv.soDienThoai, v.maHoaDon, v.thang, v.nam,
       v.hanThanhToan,
       DATEDIFF(DAY, v.hanThanhToan, CAST(GETDATE() AS date))
         AS soNgayQuaHan,
       v.soTienConNo
FROM vw_HoaDon v
JOIN Hop_dong_thue hd ON hd.maHopDong = v.maHopDong
JOIN Sinh_vien sv     ON sv.maSv = hd.maSv
JOIN Phong_tro p      ON p.maPhong = hd.maPhong
JOIN Nha_tro nt       ON nt.maNhaTro = p.maNhaTro
WHERE v.laQuaHan = 1
ORDER BY soNgayQuaHan DESC;
GO

-- Câu 18. Tổng nợ theo sinh viên đại diện
SELECT sv.maSv, sv.hoTen, sv.soDienThoai,
  COUNT(*) AS soHoaDonConNo,
  SUM(v.soTienConNo) AS tongNo,
  SUM(CASE WHEN v.laQuaHan = 1
           THEN v.soTienConNo ELSE 0 END) AS noQuaHan
FROM vw_HoaDon v
JOIN Hop_dong_thue hd ON hd.maHopDong = v.maHopDong
JOIN Sinh_vien sv     ON sv.maSv = hd.maSv
WHERE v.soTienConNo > 0
GROUP BY sv.maSv, sv.hoTen, sv.soDienThoai
ORDER BY tongNo DESC;
GO


/* =====================================================================
   NHÓM 5 - THỦ TỤC XỬ LÝ NGHIỆP VỤ (câu 19 - 25)
   ===================================================================== */

-- Câu 19. Lập hợp đồng: sinh viên SV021 thuê phòng P021
BEGIN TRAN;
  DECLARE @hd varchar(10);
  EXEC sp_LapHopDong 'P021', 'SV021', '2026-11-26', '2026-12-01',
       1700000, @chiSoDienBanDau = 120, @chiSoNuocBanDau = 15,
       @maHopDong = @hd OUTPUT;
  SELECT * FROM Hop_dong_thue   WHERE maHopDong = @hd;
  SELECT * FROM Chi_tiet_o_ghep WHERE maHopDong = @hd;
  SELECT maPhong, trangThai FROM Phong_tro WHERE maPhong = 'P021';
IF @@TRANCOUNT > 0 ROLLBACK;
GO

-- Câu 20. Thêm người ở ghép: sinh viên SV022 vào hợp đồng HD006
BEGIN TRAN;
  EXEC sp_ThemNguoiOGhep 'HD006', 'SV022', '2026-11-26';
  SELECT * FROM Chi_tiet_o_ghep WHERE maHopDong = 'HD006';
IF @@TRANCOUNT > 0 ROLLBACK;
GO

-- Câu 21. Gia hạn hợp đồng HD003 thêm 12 tháng
BEGIN TRAN;
  -- Trước khi gia hạn
  SELECT maHopDong, ngayHetHopDongDuKien
  FROM Hop_dong_thue WHERE maHopDong = 'HD003';
  -- Gia hạn rồi xem lại
  EXEC sp_GiaHanHopDong 'HD003', 12;
  SELECT maHopDong, ngayHetHopDongDuKien
  FROM Hop_dong_thue WHERE maHopDong = 'HD003';
IF @@TRANCOUNT > 0 ROLLBACK;
GO

-- Câu 22. Lập hóa đơn tháng cho hợp đồng HD011
BEGIN TRAN;
  DECLARE @hdn varchar(10);
  EXEC sp_LapHoaDon 'HD011', 1095, 212, @maHoaDon = @hdn OUTPUT;
  SELECT maHopDong,thang,nam,ngayBatDauKy,ngayKetThucKy, tienNuoc,tienPhong,tienDichVu,tongTienHoaDon FROM Hoa_don WHERE maHoaDon = @hdn;
IF @@TRANCOUNT > 0 ROLLBACK;
GO

-- Câu 23. Ghi nhận thanh toán hai lần cho hóa đơn HDN055
BEGIN TRAN;
  EXEC sp_GhiNhanThanhToan 'HDN055', 1000000, N'Tiền mặt';
  EXEC sp_GhiNhanThanhToan 'HDN055', 500000, N'Chuyển khoản',
       @ghiChu = N'Đóng lần 2';
  SELECT maHoaDon, tongTienHoaDon, soTienDaThanhToan,
         soTienConNo, trangThaiThanhToan
  FROM vw_HoaDon WHERE maHoaDon = 'HDN055';
IF @@TRANCOUNT > 0 ROLLBACK;
GO

-- Câu 24. Thanh lý hợp đồng HD008 ngày 25/11/2026
BEGIN TRAN;
  EXEC sp_ThanhLyHopDong 'HD008', '2026-11-25', 3540, 274;
  SELECT * FROM Hop_dong_thue WHERE maHopDong = 'HD008';
  SELECT maHoaDon, ngayBatDauKy, ngayKetThucKy, tongTienHoaDon,
         soTienConNo, trangThaiThanhToan
  FROM vw_HoaDon WHERE maHopDong = 'HD008' ORDER BY ngayBatDauKy;
  SELECT maPhong, trangThai FROM Phong_tro WHERE maPhong = 'P009';
IF @@TRANCOUNT > 0 ROLLBACK;
GO

-- Câu 25. Chuyển phòng: sinh viên SV018 chuyển từ phòng P003 sang P013
BEGIN TRAN;
  DECLARE @hdMoi varchar(10);
  EXEC sp_ChuyenPhong 'HD010', '2026-11-20', 4180, 256, 'P013',
       2100000, @maHopDongMoi = @hdMoi OUTPUT;
  SELECT maHopDong, maPhong, maSv, ngayBatDauTinhTien,
         ngayTraPhongThucTe, trangThaiHopDong
  FROM Hop_dong_thue WHERE maHopDong IN ('HD010', @hdMoi);
  SELECT maPhong, trangThai FROM Phong_tro
  WHERE maPhong IN ('P003', 'P013');
IF @@TRANCOUNT > 0 ROLLBACK;
GO
