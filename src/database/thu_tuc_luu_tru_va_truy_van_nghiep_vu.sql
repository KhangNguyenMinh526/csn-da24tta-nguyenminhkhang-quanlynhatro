/* =====================================================================
   MỨC 5 – NGHIỆP VỤ (câu 28 – 34)
   CSDL: [QLPT-CSN]. Chạy sau 02_create_tables.sql và 04_seed_data.sql.

   Mẫu chung của mỗi thủ tục:
     SET XACT_ABORT ON  -> gặp lỗi bất kỳ thì hủy cả transaction
     BEGIN TRY  BEGIN TRAN ... COMMIT  END TRY
     BEGIN CATCH  IF @@TRANCOUNT > 0 ROLLBACK;  THROW;  END CATCH
   Mã mới (HD..., HDN..., TT...) tự sinh = số lớn nhất hiện có + 1.
   WITH (UPDLOCK, HOLDLOCK) giữ khóa đến hết transaction để hai người
   lập cùng lúc không lấy trùng mã.

   Phần THỬ NGHIỆM ở cuối file bọc trong BEGIN TRAN ... ROLLBACK,
   chạy xong dữ liệu mẫu trở lại như cũ.
   ===================================================================== */
USE [QLPT-CSN];
GO

/* ---------------------------------------------------------------------
   CÂU 31. sp_LapHoaDon – lập hóa đơn cho kỳ tiếp theo của một hợp đồng
   (viết trước vì câu 33 gọi lại)
   - Kỳ thứ k: bắt đầu = ngayBatDauTinhTien + (k-1) tháng,
               kết thúc = ngayBatDauTinhTien + k tháng            (RB33)
     Cộng từ ngày gốc chứ không cộng nối tiếp, để mốc 31 không bị trôi
     (31/01 -> 28/02 -> 31/03, DATEADD tự lấy ngày cuối tháng).
   - @ngayKetThucKy chỉ truyền khi là kỳ cuối lẻ (thanh lý giữa kỳ).
   - Chỉ số cũ = chỉ số mới kỳ trước, kỳ đầu = chỉ số ban đầu HĐ  (RB35)
   - Bảng giá: của nhà trọ chứa phòng, hiệu lực vào ngày cuối kỳ  (RB41)
   - Tiền: điện, nước theo đơn giá (RB37); phòng đủ tháng hoặc
     theo ngày / 30 (RB38); dịch vụ trọn gói (RB39)
   --------------------------------------------------------------------- */
CREATE OR ALTER PROCEDURE sp_LapHoaDon
    @maHopDong      varchar(10),
    @chiSoDienMoi   int,
    @chiSoNuocMoi   int,
    @ngayKetThucKy  date        = NULL,    -- NULL = kỳ đủ tháng
    @maHoaDon       varchar(10) = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;--gặp lỗi dừng toàn bộ 
    BEGIN TRY
        BEGIN TRAN;

        DECLARE @ngayBatDauHD date, @giaThue decimal(12,0), @maNhaTro varchar(10),
                @trangThai nvarchar(50), @dienBanDau int, @nuocBanDau int;

        SELECT @ngayBatDauHD = h.ngayBatDauTinhTien, @giaThue = h.giaThueThoaThuan,
               @trangThai = h.trangThaiHopDong, @maNhaTro = p.maNhaTro,
               @dienBanDau = h.chiSoDienBanDau, @nuocBanDau = h.chiSoNuocBanDau
        FROM Hop_dong_thue h
        JOIN Phong_tro p ON p.maPhong = h.maPhong
        WHERE h.maHopDong = @maHopDong;

        IF @ngayBatDauHD IS NULL
            THROW 51001, N'Không tìm thấy hợp đồng.', 1;
        IF @trangThai <> N'Đang hiệu lực'
            THROW 51002, N'Hợp đồng đã thanh lý, không lập thêm hóa đơn.', 1;

        -- Kỳ thứ k và chỉ số cũ
        DECLARE @k int, @dienCu int, @nuocCu int;
        SELECT @k = COUNT(*) + 1 FROM Hoa_don WHERE maHopDong = @maHopDong;

        SELECT TOP (1) @dienCu = chiSoDienMoi, @nuocCu = chiSoNuocMoi
        FROM Hoa_don WHERE Hoa_don.maHopDong = @maHopDong
        ORDER BY ngayBatDauKy DESC;--lay hoa don mới nhất

        SET @dienCu = ISNULL(@dienCu, @dienBanDau);--có thể là hóa đơn đầu tiên của 1 hợp đồng
        SET @nuocCu = ISNULL(@nuocCu, @nuocBanDau);--

        DECLARE @batDauKy   date = DATEADD(MONTH, @k - 1, @ngayBatDauHD),
                @ketThucDu  date = DATEADD(MONTH, @k,     @ngayBatDauHD);

        IF @ngayKetThucKy IS NULL
            SET @ngayKetThucKy = @ketThucDu;
        ELSE IF @ngayKetThucKy <= @batDauKy OR @ngayKetThucKy > @ketThucDu
            THROW 51003, N'Ngày kết thúc kỳ lẻ phải nằm trong kỳ đang lập.', 1;

        IF @chiSoDienMoi < @dienCu OR @chiSoNuocMoi < @nuocCu
            THROW 51004, N'RB35: Chỉ số mới nhỏ hơn chỉ số cũ.', 1;

        -- Bảng giá có hiệu lực vào ngày cuối kỳ (RB41)
        DECLARE @maBangGia varchar(10), @giaDien decimal(12,0),
                @giaNuoc decimal(12,0), @giaDV decimal(12,0);
        SELECT @maBangGia = maBangGia, @giaDien = donGiaDien,
               @giaNuoc = donGiaNuoc, @giaDV = giaDichVu
        FROM Bang_gia
        WHERE maNhaTro = @maNhaTro
          AND ngayApDung <= @ngayKetThucKy
          AND (ngayKetThuc IS NULL OR ngayKetThuc >= @ngayKetThucKy);

        IF @maBangGia IS NULL
            THROW 51005, N'RB41: Nhà trọ chưa có bảng giá hiệu lực cho kỳ này.', 1;

        -- Tính tiền (RB37, RB38, RB39)
        DECLARE @tienPhong decimal(12,0) =
            CASE WHEN @ngayKetThucKy = @ketThucDu THEN @giaThue
                 ELSE ROUND(DATEDIFF(DAY, @batDauKy, @ngayKetThucKy) * @giaThue / 30, 0) END;

        -- Sinh mã HDNxxx
        SELECT @maHoaDon = 'HDN' + FORMAT(ISNULL(MAX(CAST(SUBSTRING(maHoaDon, 4, 10) AS int)), 0) + 1, '000')
        FROM Hoa_don WITH (UPDLOCK, HOLDLOCK);

        INSERT INTO Hoa_don (maHoaDon, maHopDong, maBangGia, thang, nam,
                             ngayBatDauKy, ngayKetThucKy,
                             chiSoDienCu, chiSoDienMoi, tienDien,
                             chiSoNuocCu, chiSoNuocMoi, tienNuoc,
                             tienPhong, tienDichVu)
        VALUES (@maHoaDon, @maHopDong, @maBangGia, MONTH(@batDauKy), YEAR(@batDauKy),
                @batDauKy, @ngayKetThucKy,
                @dienCu, @chiSoDienMoi, (@chiSoDienMoi - @dienCu) * @giaDien,
                @nuocCu, @chiSoNuocMoi, (@chiSoNuocMoi - @nuocCu) * @giaNuoc,
                @tienPhong, @giaDV);

        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH
END;
GO

/* ---------------------------------------------------------------------
   CÂU 28. sp_LapHopDong – lập hợp đồng mới
   1 transaction gồm 3 bước:
     (1) thêm Hop_dong_thue   (2) thêm người đại diện vào Chi_tiet_o_ghep
     (3) phòng chuyển "Đang được thuê"                         (RB28, RB29)
   - Chỉ phòng "Còn trống" của nhà trọ "Đang hoạt động" mới lập được.
   - giaThueThoaThuan chụp từ Phong_tro.giaThue lúc ký           (RB24)
   - Hết hạn dự kiến mặc định = bắt đầu + 1 năm                   (RB22)
   - Chỉ số ban đầu bỏ trống thì lấy chỉ số kết thúc của hợp đồng
     trước đó của phòng (nếu có).
   --------------------------------------------------------------------- */
CREATE OR ALTER PROCEDURE sp_LapHopDong
    @maPhong            varchar(10),
    @maSv               varchar(10),
    @ngayLap            date,
    @ngayBatDau         date,
    @tienCoc            decimal(12,0),
    @chiSoDienBanDau    int  = NULL,
    @chiSoNuocBanDau    int  = NULL,
    @ngayHetHan         date = NULL,
    @maHopDong          varchar(10) = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRAN;

        DECLARE @trangThaiPhong nvarchar(50), @trangThaiNT nvarchar(50), @giaThue decimal(12,0);

        SELECT @trangThaiPhong = p.trangThai, @trangThaiNT = nt.trangThai, @giaThue = p.giaThue
        FROM Phong_tro p WITH (UPDLOCK)
        JOIN Nha_tro nt ON nt.maNhaTro = p.maNhaTro
        WHERE p.maPhong = @maPhong;

        IF @trangThaiPhong IS NULL
            THROW 52801, N'Không tìm thấy phòng.', 1;
        IF @trangThaiNT <> N'Đang hoạt động'
            THROW 52802, N'Nhà trọ không trong trạng thái hoạt động.', 1;
        IF @trangThaiPhong <> N'Còn trống'
            THROW 52803, N'RB28: Chỉ phòng "Còn trống" mới được lập hợp đồng.', 1;
        IF NOT EXISTS (SELECT 1 FROM Sinh_vien WHERE maSv = @maSv)
            THROW 52804, N'Không tìm thấy sinh viên.', 1;
        IF EXISTS (SELECT 1 FROM Chi_tiet_o_ghep WHERE maSv = @maSv AND ngayRoiDi IS NULL)
            THROW 52805, N'RB53: Sinh viên đang ở một phòng khác.', 1;

        -- Chỉ số ban đầu: lấy từ hợp đồng gần nhất của phòng nếu không nhập
        IF @chiSoDienBanDau IS NULL OR @chiSoNuocBanDau IS NULL
            SELECT TOP (1)
                   @chiSoDienBanDau = ISNULL(@chiSoDienBanDau, chiSoDienKetThuc),
                   @chiSoNuocBanDau = ISNULL(@chiSoNuocBanDau, chiSoNuocKetThuc)
            FROM Hop_dong_thue
            WHERE maPhong = @maPhong AND trangThaiHopDong = N'Đã thanh lý'
            ORDER BY ngayTraPhongThucTe DESC;

        IF @chiSoDienBanDau IS NULL OR @chiSoNuocBanDau IS NULL
            THROW 52806, N'Phòng chưa có lịch sử, cần nhập chỉ số điện nước ban đầu.', 1;

        -- Sinh mã HDxxx
        SELECT @maHopDong = 'HD' + FORMAT(ISNULL(MAX(CAST(SUBSTRING(maHopDong, 3, 10) AS int)), 0) + 1, '000')
        FROM Hop_dong_thue WITH (UPDLOCK, HOLDLOCK);

        -- (1) Hợp đồng
        INSERT INTO Hop_dong_thue (maHopDong, maPhong, maSv, ngayLap, ngayBatDauTinhTien,
                                   ngayHetHopDongDuKien, giaThueThoaThuan, tienCoc,
                                   chiSoDienBanDau, chiSoNuocBanDau)
        VALUES (@maHopDong, @maPhong, @maSv, @ngayLap, @ngayBatDau,
                ISNULL(@ngayHetHan, DATEADD(YEAR, 1, @ngayBatDau)), @giaThue, @tienCoc,
                @chiSoDienBanDau, @chiSoNuocBanDau);

        -- (2) Người đại diện ở trong phòng từ ngày bắt đầu tính tiền (RB29)
        INSERT INTO Chi_tiet_o_ghep (maHopDong, maSv, vaiTro, ngayVaoO)
        VALUES (@maHopDong, @maSv, N'Người đại diện thuê phòng', @ngayBatDau);

        -- (3) Phòng chuyển trạng thái (RB28)
        UPDATE Phong_tro SET trangThai = N'Đang được thuê' WHERE maPhong = @maPhong;

        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH
END;
GO

/* ---------------------------------------------------------------------
   CÂU 29. sp_ThemNguoiOGhep – thêm người ở ghép
   Kiểm tra sức chứa do trigger trg_OGhep_KiemTra (RB56) đảm nhận;
   thủ tục chỉ kiểm tra trước để báo lỗi dễ hiểu hơn.
   --------------------------------------------------------------------- */
CREATE OR ALTER PROCEDURE sp_ThemNguoiOGhep
    @maHopDong  varchar(10),
    @maSv       varchar(10),
    @ngayVaoO   date
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM Hop_dong_thue
                   WHERE maHopDong = @maHopDong AND trangThaiHopDong = N'Đang hiệu lực')
        THROW 52901, N'Hợp đồng không tồn tại hoặc đã thanh lý.', 1;

    IF EXISTS (SELECT 1 FROM Chi_tiet_o_ghep WHERE maSv = @maSv AND ngayRoiDi IS NULL)
        THROW 52902, N'RB53: Sinh viên đang ở một phòng khác.', 1;

    INSERT INTO Chi_tiet_o_ghep (maHopDong, maSv, vaiTro, ngayVaoO)
    VALUES (@maHopDong, @maSv, N'Người ở ghép', @ngayVaoO);   -- trigger RB55, RB56 kiểm tra sức chứa->vi phạm->roll back
END;
GO

/* ---------------------------------------------------------------------
   CÂU 30. sp_GiaHanHopDong – gia hạn: giữ hợp đồng, dời ngày hết hạn (RB22)
   Cộng thêm @soThang vào ngày hết hạn hiện tại.
   --------------------------------------------------------------------- */
CREATE OR ALTER PROCEDURE sp_GiaHanHopDong
    @maHopDong  varchar(10),
    @soThang    int = 12
AS
BEGIN
    SET NOCOUNT ON;

    IF @soThang <= 0
        THROW 53001, N'Số tháng gia hạn phải lớn hơn 0.', 1;

    UPDATE Hop_dong_thue
    SET ngayHetHopDongDuKien = DATEADD(MONTH, @soThang, ngayHetHopDongDuKien)
    WHERE maHopDong = @maHopDong
      AND trangThaiHopDong = N'Đang hiệu lực';

    IF @@ROWCOUNT = 0
        THROW 53002, N'Hợp đồng không tồn tại hoặc đã thanh lý.', 1;
END;
GO

/* ---------------------------------------------------------------------
   CÂU 32. sp_GhiNhanThanhToan – ghi một lần đóng tiền
   Một hóa đơn đóng được nhiều lần; tổng không vượt tổng tiền: trigger
   trg_ThanhToan_KhongVuotTong (RB43). Thủ tục kiểm tra trước để báo số
   tiền còn nợ.
   --------------------------------------------------------------------- */
CREATE OR ALTER PROCEDURE sp_GhiNhanThanhToan
    @maHoaDon       varchar(10),
    @soTien         decimal(12,0),
    @hinhThuc       nvarchar(30),
    @ngayThanhToan  date          = NULL,     -- NULL = hôm nay
    @ghiChu         nvarchar(250) = NULL,
    @maThanhToan    varchar(10)   = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRAN;

        DECLARE @conNo decimal(12,0);
        SELECT @conNo = soTienConNo FROM vw_HoaDon WHERE maHoaDon = @maHoaDon;

        IF @conNo IS NULL
            THROW 53201, N'Không tìm thấy hóa đơn.', 1;
        IF @conNo = 0
            THROW 53202, N'Hóa đơn đã thanh toán đủ.', 1;
        IF @soTien > @conNo
        BEGIN
            DECLARE @msg nvarchar(200) = N'RB43: Số tiền vượt số còn nợ (' + FORMAT(@conNo, 'N0') + N' đ).';
            THROW 53203, @msg, 1;
        END

        SELECT @maThanhToan = 'TT' + FORMAT(ISNULL(MAX(CAST(SUBSTRING(maThanhToan, 3, 10) AS int)), 0) + 1, '000')
        FROM Thanh_toan WITH (UPDLOCK, HOLDLOCK)
        

        INSERT INTO Thanh_toan (maThanhToan, maHoaDon, ngayThanhToan, soTien, hinhThuc, ghiChu)
        VALUES (@maThanhToan, @maHoaDon, ISNULL(@ngayThanhToan, CAST(GETDATE() AS date)),
                @soTien, @hinhThuc, @ghiChu);

        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH
END;
GO

/* ---------------------------------------------------------------------
   CÂU 33. sp_ThanhLyHopDong – thanh lý (RB27)
     (1) Lập hóa đơn kỳ cuối (lẻ hoặc đủ tháng) bằng sp_LapHoaDon
     (2) Thu hết nợ của mọi hóa đơn còn nợ
     (3) Ghi ngày trả, chỉ số kết thúc, hoàn cọc, trạng thái "Đã thanh lý"
     (4) Mọi người còn ở ghi ngày rời đi
     (5) Phòng chuyển "Còn trống"
   Ngày trả phải rơi vào kỳ kế tiếp chưa lập hóa đơn; nếu trùng đúng
   ngày cuối của kỳ đã lập thì không cần hóa đơn mới.
   --------------------------------------------------------------------- */
CREATE OR ALTER PROCEDURE sp_ThanhLyHopDong
    @maHopDong      varchar(10),
    @ngayTra        date,
    @chiSoDienCuoi  int,
    @chiSoNuocCuoi  int,
    @hinhThucThu    nvarchar(30) = N'Tiền mặt'
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRAN;

        DECLARE @maPhong varchar(10), @trangThai nvarchar(50), @ngayBatDauHD date;
        SELECT @maPhong = maPhong, @trangThai = trangThaiHopDong, @ngayBatDauHD = ngayBatDauTinhTien
        FROM Hop_dong_thue WITH (UPDLOCK)
        WHERE maHopDong = @maHopDong;

        IF @maPhong IS NULL
            THROW 53301, N'Không tìm thấy hợp đồng.', 1;
        IF @trangThai <> N'Đang hiệu lực'
            THROW 53302, N'Hợp đồng đã thanh lý trước đó.', 1;

        -- Kỳ kế tiếp chưa lập hóa đơn
        DECLARE @k int, @batDauKyMoi date, @ketThucKyMoi date;
        SELECT @k = COUNT(*) + 1 FROM Hoa_don WHERE maHopDong = @maHopDong;
        SET @batDauKyMoi  = DATEADD(MONTH, @k - 1, @ngayBatDauHD);
        SET @ketThucKyMoi = DATEADD(MONTH, @k,     @ngayBatDauHD);

        IF @ngayTra < @batDauKyMoi
            THROW 53303, N'Ngày trả phòng nằm trong kỳ đã lập hóa đơn.', 1;
        IF @ngayTra > @ketThucKyMoi
            THROW 53304, N'Còn kỳ trước ngày trả chưa lập hóa đơn, hãy lập hóa đơn các kỳ đó trước.', 1;

        -- (1) Hóa đơn kỳ cuối
        IF @ngayTra > @batDauKyMoi
            EXEC sp_LapHoaDon @maHopDong, @chiSoDienCuoi, @chiSoNuocCuoi, @ngayKetThucKy = @ngayTra;

        -- Chỉ số kết thúc phải bằng chỉ số mới của hóa đơn cuối  (RB25)
        DECLARE @dienCuoi int, @nuocCuoi int;
        SELECT TOP (1) @dienCuoi = chiSoDienMoi, @nuocCuoi = chiSoNuocMoi
        FROM Hoa_don WHERE maHopDong = @maHopDong
        ORDER BY ngayBatDauKy DESC;

        IF @dienCuoi IS NULL OR @dienCuoi <> @chiSoDienCuoi OR @nuocCuoi <> @chiSoNuocCuoi
            THROW 53305, N'RB25: Chỉ số kết thúc không khớp hóa đơn kỳ cuối.', 1;

        -- (2) Thu hết nợ: mỗi hóa đơn còn nợ ghi một lần thanh toán
        DECLARE @soTT int;
        SELECT @soTT = ISNULL(MAX(CAST(SUBSTRING(maThanhToan, 3, 10) AS int)), 0)
        FROM Thanh_toan WITH (UPDLOCK, HOLDLOCK);

        INSERT INTO Thanh_toan (maThanhToan, maHoaDon, ngayThanhToan, soTien, hinhThuc, ghiChu)
        SELECT 'TT' + FORMAT(@soTT + ROW_NUMBER() OVER (ORDER BY v.maHoaDon), '000'),
               v.maHoaDon, @ngayTra, v.soTienConNo, @hinhThucThu, N'Thu khi thanh lý hợp đồng'
        FROM vw_HoaDon v
        WHERE v.maHopDong = @maHopDong AND v.soTienConNo > 0;

        -- (3) Hợp đồng (RB23, RB25, RB26)
        UPDATE Hop_dong_thue
        SET ngayTraPhongThucTe = @ngayTra,
            chiSoDienKetThuc   = @dienCuoi,
            chiSoNuocKetThuc   = @nuocCuoi,
            tienCocHoanTra     = tienCoc,
            trangThaiHopDong   = N'Đã thanh lý'
        WHERE maHopDong = @maHopDong;

        -- (4) Người còn ở rời đi
        UPDATE Chi_tiet_o_ghep
        SET ngayRoiDi = @ngayTra
        WHERE maHopDong = @maHopDong AND ngayRoiDi IS NULL;

        -- (5) Phòng trống
        UPDATE Phong_tro SET trangThai = N'Còn trống' WHERE maPhong = @maPhong;

        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH
END;
GO

/* ---------------------------------------------------------------------
   CÂU 34. sp_ChuyenPhong – chuyển phòng / chuyển nhà trọ
   Thanh lý hợp đồng cũ rồi lập hợp đồng mới cho người đại diện, trong
   MỘT transaction: bước sau lỗi thì bước trước cũng bị hủy.
   Hợp đồng cũ vẫn giữ lại (trạng thái "Đã thanh lý") làm lịch sử.
   Người ở ghép muốn theo sang thì thêm bằng sp_ThemNguoiOGhep.
   --------------------------------------------------------------------- */
CREATE OR ALTER PROCEDURE sp_ChuyenPhong
    @maHopDongCu        varchar(10),
    @ngayChuyen         date,
    @chiSoDienCuoi      int,            -- chốt phòng cũ
    @chiSoNuocCuoi      int,
    @maPhongMoi         varchar(10),
    @tienCocMoi         decimal(12,0),
    @chiSoDienBanDau    int = NULL,     -- phòng mới
    @chiSoNuocBanDau    int = NULL,
    @maHopDongMoi       varchar(10) = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRAN;

        DECLARE @maSv varchar(10);
        SELECT @maSv = maSv FROM Hop_dong_thue WHERE maHopDong = @maHopDongCu;

        EXEC sp_ThanhLyHopDong @maHopDongCu, @ngayChuyen, @chiSoDienCuoi, @chiSoNuocCuoi;

        EXEC sp_LapHopDong @maPhongMoi, @maSv, @ngayChuyen, @ngayChuyen, @tienCocMoi,
                           @chiSoDienBanDau, @chiSoNuocBanDau,
                           @maHopDong = @maHopDongMoi OUTPUT;

        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH
END;
GO


/* =====================================================================
   THỬ NGHIỆM – mỗi khối chạy riêng (bôi đen rồi F5).
   BEGIN TRAN ... ROLLBACK: xem kết quả xong dữ liệu trở lại như cũ.
   Muốn lưu thật thì đổi ROLLBACK thành COMMIT.
   ===================================================================== */

-- 28. SV021 thuê phòng D1 (P021, nhà trọ NT006 chưa có hợp đồng nào)
BEGIN TRAN;
    DECLARE @hd varchar(10);
    EXEC sp_LapHopDong 'P021', 'SV021', '2026-11-26', '2026-12-01', 1700000,
                       @chiSoDienBanDau = 120, @chiSoNuocBanDau = 15, @maHopDong = @hd OUTPUT;
    SELECT * FROM Hop_dong_thue   WHERE maHopDong = @hd;
    SELECT * FROM Chi_tiet_o_ghep WHERE maHopDong = @hd;
    SELECT maPhong, trangThai FROM Phong_tro WHERE maPhong = 'P021';
IF @@TRANCOUNT > 0 ROLLBACK;
GO

-- 28 (lỗi). Phòng P001 đang được thuê -> RB28
EXEC sp_LapHopDong 'P001', 'SV021', '2026-11-26', '2026-12-01', 1500000, 100, 10;
GO

-- 29. Thêm SV022 vào HD006 (P015 sức chứa 3, đang 1 người) -> thành công
BEGIN TRAN;
    EXEC sp_ThemNguoiOGhep 'HD006', 'SV022', '2026-11-26';
    SELECT * FROM Chi_tiet_o_ghep WHERE maHopDong = 'HD006';
IF @@TRANCOUNT > 0 ROLLBACK;
GO

-- 29 (lỗi). HD002 (P005 sức chứa 2) đã đủ 2 người -> trigger RB56
EXEC sp_ThemNguoiOGhep 'HD002', 'SV022', '2026-11-26';
GO

-- 30. Gia hạn HD003 (hết hạn 10/12/2026) thêm 12 tháng -> 10/12/2027
BEGIN TRAN;
    EXEC sp_GiaHanHopDong 'HD003', 12;
    SELECT maHopDong, ngayHetHopDongDuKien FROM Hop_dong_thue WHERE maHopDong = 'HD003';
IF @@TRANCOUNT > 0 ROLLBACK;
GO

-- 31. Lập hóa đơn kỳ tiếp theo của HD011 (kỳ 01/11 – 01/12/2026)
BEGIN TRAN;
    DECLARE @hdn varchar(10);
    EXEC sp_LapHoaDon 'HD011', 1095, 212, @maHoaDon = @hdn OUTPUT;
    SELECT * FROM Hoa_don WHERE maHoaDon = @hdn;
IF @@TRANCOUNT > 0 ROLLBACK;
GO

-- 32. HDN055 (quá hạn) đóng 2 lần
BEGIN TRAN;
    SELECT maHoaDon, tongTienHoaDon, soTienDaThanhToan, soTienConNo FROM vw_HoaDon WHERE maHoaDon = 'HDN055';
    EXEC sp_GhiNhanThanhToan 'HDN055', 1000000, N'Tiền mặt';
    EXEC sp_GhiNhanThanhToan 'HDN055', 500000,  N'Chuyển khoản', @ghiChu = N'Đóng lần 2';
    SELECT maHoaDon, tongTienHoaDon, soTienDaThanhToan, soTienConNo, trangThaiThanhToan
    FROM vw_HoaDon WHERE maHoaDon = 'HDN055';
    -- Đóng vượt số còn nợ -> lỗi RB43 (bỏ comment để thử)
    -- EXEC sp_GhiNhanThanhToan 'HDN055', 99000000, N'Tiền mặt';
IF @@TRANCOUNT > 0 ROLLBACK;
GO

-- 33. Thanh lý HD008 ngày 25/11/2026 (kỳ cuối lẻ 10/11 – 25/11, đang nợ quá hạn)
BEGIN TRAN;
    EXEC sp_ThanhLyHopDong 'HD008', '2026-11-25', 3540, 274;
    SELECT * FROM Hop_dong_thue WHERE maHopDong = 'HD008';
    SELECT maHoaDon, ngayBatDauKy, ngayKetThucKy, tongTienHoaDon, soTienDaThanhToan, soTienConNo, trangThaiThanhToan
    FROM vw_HoaDon WHERE maHopDong = 'HD008' ORDER BY ngayBatDauKy;
    SELECT * FROM Chi_tiet_o_ghep WHERE maHopDong = 'HD008';
    SELECT maPhong, trangThai FROM Phong_tro WHERE maPhong = 'P009';
IF @@TRANCOUNT > 0 ROLLBACK;
GO

-- 34. SV018 chuyển từ HD010 (P003, NT001) sang P013 (NT003) ngày 20/11/2026
BEGIN TRAN;
    DECLARE @hdMoi varchar(10);
    EXEC sp_ChuyenPhong 'HD010', '2026-11-20', 4180, 256, 'P013', 2100000,
                        @maHopDongMoi = @hdMoi OUTPUT;
    SELECT maHopDong, maPhong, maSv, ngayBatDauTinhTien, ngayTraPhongThucTe, trangThaiHopDong
    FROM Hop_dong_thue WHERE maHopDong IN ('HD010', @hdMoi);
    SELECT * FROM Chi_tiet_o_ghep WHERE maSv = 'SV018' ORDER BY ngayVaoO;
    SELECT maPhong, trangThai FROM Phong_tro WHERE maPhong IN ('P003', 'P013');
IF @@TRANCOUNT > 0 ROLLBACK;
GO

-- 34 (lỗi). Chuyển sang phòng đang có người -> thanh lý cũng bị hủy
EXEC sp_ChuyenPhong 'HD010', '2026-11-20', 4180, 256, 'P001', 1500000;
GO
SELECT maHopDong, trangThaiHopDong FROM Hop_dong_thue WHERE maHopDong = 'HD010';  -- vẫn "Đang hiệu lực"
GO
