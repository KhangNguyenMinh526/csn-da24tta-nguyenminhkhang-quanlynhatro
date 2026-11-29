Use [QLPT-CSN]
Go
CREATE TABLE Chu_nha_tro(
	maChuTro VARCHAR(10) NOT NULL  ,
	CCCD VARCHAR(12) NOT NULL,
	tenChuTro NVARCHAR(50) NOT NULL,
	soDienThoai VARCHAR(10) NOT NULL,
	diaChi NVARCHAR(200) NOT NULL,
	CONSTRAINT PK_ChuNhaTro PRIMARY KEY (maChuTro),
    -- RB1: CCCD là duy nhất
    CONSTRAINT UQ_Chu_nha_tro_CCCD UNIQUE (CCCD),

    -- RB3: soDienThoai là duy nhất
    CONSTRAINT UQ_Ch_nha_tro_Sdt UNIQUE (soDienThoai),

    -- RB2: CCCD đúng 12 chữ số
    CONSTRAINT CK_ChuNhaTro_CCCD
        CHECK (LEN(CCCD) = 12 AND CCCD NOT LIKE '%[^0-9]%'),

    -- RB2: SĐT đúng 10 chữ số, bắt đầu bằng 0
    CONSTRAINT CK_ChuNhaTro_SDT CHECK (LEN(soDienThoai) = 10 AND soDienThoai LIKE '0%'
               AND soDienThoai NOT LIKE '%[^0-9]%')
);
Go
CREATE TABLE Phuong_xa (
    maPhuongXa   VARCHAR(10)    NOT NULL,
    tenPhuongXa  NVARCHAR(100)  NOT NULL,
    loai         NVARCHAR(10)   NOT NULL,

    CONSTRAINT PK_PhuongXa PRIMARY KEY (maPhuongXa),

    -- RB4: loai chỉ thuộc là Phường hoặc Xã
    CONSTRAINT CK_PhuongXa_Loai CHECK (loai =N'Phường' or loai= N'Xã')
);
Go

CREATE TABLE Nha_tro(
    maNhaTro varchar(10) NOT NULL,
    tenTro nvarchar(50) NOT NULL,
    soNhaDuong nvarchar(200) NOT NULL,
    trangThai nvarchar(50) NOT NULL CONSTRAINT DF_NhaTro_TrangThai DEFAULT N'Đang hoạt động',
    maPhuongXa  varchar(10)    NOT NULL,
    maChuTro    varchar(10)    NOT NULL,
    Constraint PK_NhaTro PRIMARY KEY (maNhaTro),
    --RB5: Nha_tro.trangThai chỉ nhận một trong các giá trị: 
    --Đang hoạt động, Tạm dừng để bảo trì sửa chữa, Dừng kinh doanh.
    Constraint CK_Nha_tro_trangThai 
        Check(trangThai = N'Đang hoạt động' or trangThai=N'Tạm dừng để bảo trì sửa chữa'
            or trangThai=N'Dừng kinh doanh'),
    --RB52: không xóa khi đang được tham chiếu
    Constraint FK_NhaTro_PhuongXa FOREIGN KEY(maPhuongXa) 
        REFERENCES Phuong_xa(maPhuongXa) ON DELETE NO ACTION ON UPDATE NO ACTION,
    Constraint FK_NhaTro_ChuTro FOREIGN KEY(maChuTro) 
        REFERENCES Chu_nha_tro(maChuTro) ON DELETE NO ACTION ON UPDATE NO ACTION
);
Go
-- Index trên khóa ngoại để lọc nhanh nhà trọ theo chủ trọ và theo phường/xã
CREATE INDEX IX_NhaTro_ChuTro   ON Nha_tro(maChuTro);
CREATE INDEX IX_NhaTro_PhuongXa ON Nha_tro(maPhuongXa);
Go

CREATE TABLE Bang_gia (
    maBangGia    varchar(10)    NOT NULL,
    maNhaTro     varchar(10)    NOT NULL,
    donGiaDien   decimal(12,0)  NOT NULL,
    donGiaNuoc   decimal(12,0)  NOT NULL,
    giaDichVu    decimal(12,0)  NOT NULL CONSTRAINT DF_BangGia_DichVu DEFAULT 0,
    ngayApDung   date NOT NULL,
    ngayKetThuc  date NULL,          -- NULL = giá hiện hành
    CONSTRAINT PK_BangGia PRIMARY KEY (maBangGia),

    -- RB6: đơn giá, phí dịch vụ >= 0
    CONSTRAINT CK_BangGia_Gia CHECK (donGiaDien >= 0 AND donGiaNuoc >= 0 AND giaDichVu >= 0),

    -- RB8: ngày kết thúc (nếu có) >= ngày áp dụng
    CONSTRAINT CK_BangGia_Ngay CHECK (ngayKetThuc IS NULL OR ngayKetThuc >= ngayApDung),

    -- RB9 (phần UNIQUE): một nhà trọ không có hai bảng giá cùng ngày áp dụng
    CONSTRAINT UQ_BangGia_NhaTro_Ngay UNIQUE (maNhaTro, ngayApDung),

    -- Quan hệ "Áp dụng" (1–n), RB52
    CONSTRAINT FK_BangGia_NhaTro FOREIGN KEY (maNhaTro)
        REFERENCES Nha_tro(maNhaTro) ON DELETE NO ACTION ON UPDATE NO ACTION
);
Go

-- RB10: mỗi nhà trọ tối đa một bảng giá hiện hành (ngayKetThuc IS NULL)
--Có thể dùng Constrain unique (maNhaTro, ngayKetThuc), 
--nhưng ở hệ qtcsdl khác null != null nên mất tác dụng => dùng index
CREATE UNIQUE INDEX UX_BangGia_HienHanh
    ON Bang_gia(maNhaTro) WHERE ngayKetThuc IS NULL;
Go
-- RB9 (phần còn lại): các khoảng áp dụng của cùng một nhà trọ không chồng lên nhau
CREATE TRIGGER trg_BangGia_KhongChongLan ON Bang_gia
AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i
               JOIN Bang_gia b ON b.maNhaTro = i.maNhaTro AND b.maBangGia <> i.maBangGia
               WHERE b.ngayApDung <= ISNULL(i.ngayKetThuc, '9999-12-31')
                 AND i.ngayApDung <= ISNULL(b.ngayKetThuc, '9999-12-31'))
                 --i.ngayApDung<=b.ngayApDung<=b.ngayKetThuc<=i.ngayKetThuc
                 --b.ngayApDung<=i.ngayApDung<=b.ngayKetThuc<=i.ngayKetThuc
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50009, N'RB9: Khoảng áp dụng bị chồng với bảng giá khác của nhà trọ.', 1;
    END
END;
GO
-- RB7 viết sau khi tạo Hoa_don (xem bên dưới)

CREATE TABLE Loai_phong (
    maLoaiPhong  varchar(10)  NOT NULL,
    coGac        bit          NOT NULL CONSTRAINT DF_LoaiPhong_Gac      DEFAULT 0,
    coMayLanh    bit          NOT NULL CONSTRAINT DF_LoaiPhong_MayLanh  DEFAULT 0,
    coNoiThat    bit          NOT NULL CONSTRAINT DF_LoaiPhong_NoiThat  DEFAULT 0,

    CONSTRAINT PK_LoaiPhong PRIMARY KEY (maLoaiPhong),

    -- RB11: mỗi tổ hợp tiện nghi là một loại phòng duy nhất
    CONSTRAINT UQ_LoaiPhong_TienNghi UNIQUE (coGac, coMayLanh, coNoiThat)
);
go

CREATE TABLE Phong_tro (
    maPhong       varchar(10)    NOT NULL,
    tenPhong      nvarchar(50)   NOT NULL,
    chieuDai      decimal(5,2)   NOT NULL,
    chieuRong     decimal(5,2)   NOT NULL,
    dienTich      AS (chieuDai * chieuRong) PERSISTED,   -- cột tính toán, không nhập
    sucChuaToiDa  int            NOT NULL,
    giaThue       decimal(12,0)  NOT NULL,
    trangThai     nvarchar(50)   NOT NULL CONSTRAINT DF_PhongTro_TrangThai DEFAULT N'Còn trống',
    maNhaTro      varchar(10)    NOT NULL,
    maLoaiPhong   varchar(10)    NOT NULL,

    CONSTRAINT PK_PhongTro PRIMARY KEY (maPhong),

    -- RB12: tên phòng không trùng trong cùng một nhà trọ
    CONSTRAINT UQ_PhongTro_NhaTro_Ten UNIQUE (maNhaTro, tenPhong),

    -- RB13: kích thước, sức chứa > 0
    CONSTRAINT CK_PhongTro_KichThuoc CHECK (chieuDai > 0 AND chieuRong > 0 AND sucChuaToiDa > 0),

    -- RB14: giá thuê > 0
    CONSTRAINT CK_PhongTro_GiaThue CHECK (giaThue > 0),

    -- RB15: trạng thái phòng
    CONSTRAINT CK_PhongTro_TrangThai CHECK (trangThai IN
        (N'Còn trống', N'Đang được thuê', N'Đang sửa chữa')),

    -- Quan hệ "Gồm" và "Phân loại" (1–n), RB52
    CONSTRAINT FK_PhongTro_NhaTro FOREIGN KEY (maNhaTro)
        REFERENCES Nha_tro(maNhaTro) ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT FK_PhongTro_LoaiPhong FOREIGN KEY (maLoaiPhong)
        REFERENCES Loai_phong(maLoaiPhong) ON DELETE NO ACTION ON UPDATE NO ACTION
);
Go
CREATE INDEX IX_PhongTro_LoaiPhong ON Phong_tro(maLoaiPhong);
Go
CREATE INDEX IX_PhongTro_DienTich ON Phong_tro(dienTich);
Go
CREATE TABLE Sinh_vien (
    maSv             varchar(10)    NOT NULL,
    hoTen            nvarchar(50)   NOT NULL,
    ngaySinh         date           NOT NULL,
    gioiTinh         nvarchar(10)   NOT NULL,
    soDienThoai      varchar(10)    NOT NULL,
    queQuan          nvarchar(200)  NOT NULL,
    CCCD             varchar(12)    NOT NULL,
    truong           nvarchar(100)  NOT NULL,
    trangThaiTamTru  bit            NOT NULL CONSTRAINT DF_SinhVien_TamTru DEFAULT 0,
    email            varchar(50)    NULL,

    CONSTRAINT PK_SinhVien PRIMARY KEY (maSv),

    -- RB17: ngày sinh phải trước ngày hiện tại
    CONSTRAINT CK_SinhVien_NgaySinh CHECK (ngaySinh < CAST(GETDATE() AS date)),

    -- RB18: giới tính
    CONSTRAINT CK_SinhVien_GioiTinh CHECK (gioiTinh IN (N'Nam', N'Nữ')),

    -- RB19, RB20: SĐT và CCCD là duy nhất
    CONSTRAINT UQ_SinhVien_SDT  UNIQUE (soDienThoai),
    CONSTRAINT UQ_SinhVien_CCCD UNIQUE (CCCD),

    -- RB2: định dạng CCCD 12 số, SĐT 10 số bắt đầu bằng 0
    CONSTRAINT CK_SinhVien_CCCD CHECK (LEN(CCCD) = 12 AND CCCD NOT LIKE '%[^0-9]%'),
    CONSTRAINT CK_SinhVien_SDT  CHECK (LEN(soDienThoai) = 10 AND soDienThoai LIKE '0%'
                                       AND soDienThoai NOT LIKE '%[^0-9]%')
);
Go

CREATE TABLE Hop_dong_thue (
    maHopDong             varchar(10)    NOT NULL,
    maPhong               varchar(10)    NOT NULL,
    maSv                  varchar(10)    NOT NULL,   -- người đại diện đứng tên
    ngayLap               date           NOT NULL,
    ngayBatDauTinhTien    date           NOT NULL,
    ngayHetHopDongDuKien  date           NOT NULL,
    ngayTraPhongThucTe    date           NULL,
    giaThueThoaThuan      decimal(12,0)  NOT NULL,
    tienCoc               decimal(12,0)  NOT NULL,
    chiSoDienBanDau       int            NOT NULL,
    chiSoDienKetThuc      int            NULL,
    chiSoNuocBanDau       int            NOT NULL,
    chiSoNuocKetThuc      int            NULL,
    tienCocHoanTra        decimal(12,0)  NOT NULL CONSTRAINT DF_HopDong_CocHoan DEFAULT 0,   -- RB26
    trangThaiHopDong      nvarchar(50)   NOT NULL CONSTRAINT DF_HopDong_TrangThai DEFAULT N'Đang hiệu lực',

    CONSTRAINT PK_HopDong PRIMARY KEY (maHopDong),
    
    -- RB21: thứ tự ngày
    CONSTRAINT CK_HopDong_NgayBatDau CHECK (ngayBatDauTinhTien >= ngayLap),
    CONSTRAINT CK_HopDong_NgayTra    CHECK (ngayTraPhongThucTe IS NULL OR ngayTraPhongThucTe >= ngayBatDauTinhTien),

    -- RB22: ngày hết hạn dự kiến sau ngày bắt đầu
    CONSTRAINT CK_HopDong_NgayHetHan CHECK (ngayHetHopDongDuKien > ngayBatDauTinhTien),

    -- RB23: trạng thái và khớp với ngày trả phòng
    CONSTRAINT CK_HopDong_TrangThai CHECK (
        (trangThaiHopDong = N'Đang hiệu lực' AND ngayTraPhongThucTe IS NULL) OR
        (trangThaiHopDong = N'Đã thanh lý'   AND ngayTraPhongThucTe IS NOT NULL)),

    -- RB24: giá thuê, cọc >= 0
    CONSTRAINT CK_HopDong_Tien CHECK (giaThueThoaThuan >= 0 AND tienCoc >= 0),

    -- RB25: chỉ số điện, nước
    CONSTRAINT CK_HopDong_ChiSo CHECK (
        chiSoDienBanDau >= 0 AND chiSoNuocBanDau >= 0
        AND (chiSoDienKetThuc IS NULL OR chiSoDienKetThuc >= chiSoDienBanDau)
        AND (chiSoNuocKetThuc IS NULL OR chiSoNuocKetThuc >= chiSoNuocBanDau)),

    -- RB26: cọc hoàn trả chỉ là 0 (chưa hoàn) hoặc bằng tiền cọc
    CONSTRAINT CK_HopDong_CocHoan CHECK (tienCocHoanTra = 0 OR tienCocHoanTra = tienCoc),

    -- Quan hệ "Được thuê" và "Đứng tên" (1–n), RB52
    CONSTRAINT FK_HopDong_Phong FOREIGN KEY (maPhong)
        REFERENCES Phong_tro(maPhong) ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT FK_HopDong_SinhVien FOREIGN KEY (maSv)
        REFERENCES Sinh_vien(maSv) ON DELETE NO ACTION ON UPDATE NO ACTION
);

-- RB28: mỗi phòng tối đa một hợp đồng đang hiệu lực
CREATE UNIQUE INDEX UX_HopDong_PhongHieuLuc
    ON Hop_dong_thue(maPhong) WHERE trangThaiHopDong = N'Đang hiệu lực';

-- Index khóa ngoại: tra lịch sử thuê theo phòng, theo sinh viên
CREATE INDEX IX_HopDong_Phong    ON Hop_dong_thue(maPhong);
CREATE INDEX IX_HopDong_SinhVien ON Hop_dong_thue(maSv);
Go
CREATE TABLE Hoa_don (
    maHoaDon        varchar(10)    NOT NULL,
    maHopDong       varchar(10)    NOT NULL,
    maBangGia       varchar(10)    NOT NULL,
    thang           int            NOT NULL,
    nam             int            NOT NULL,
    ngayBatDauKy    date           NOT NULL,
    ngayKetThucKy   date           NOT NULL,
    hanThanhToan    AS (DATEADD(MONTH, 2, ngayKetThucKy)) PERSISTED,          -- RB34
    chiSoDienCu     int            NOT NULL,
    chiSoDienMoi    int            NOT NULL,
    tienDien        decimal(12,0)  NOT NULL,
    chiSoNuocCu     int            NOT NULL,
    chiSoNuocMoi    int            NOT NULL,
    tienNuoc        decimal(12,0)  NOT NULL,
    tienPhong       decimal(12,0)  NOT NULL,
    tienDichVu      decimal(12,0)  NOT NULL,
    tongTienHoaDon  AS (tienPhong + tienDien + tienNuoc + tienDichVu) PERSISTED, -- RB40

    CONSTRAINT PK_HoaDon PRIMARY KEY (maHoaDon),

    -- RB32: mỗi hợp đồng một hóa đơn mỗi kỳ
    CONSTRAINT UQ_HoaDon_Ky UNIQUE (maHopDong, thang, nam),

    -- RB31: tháng 1–12
    CONSTRAINT CK_HoaDon_Thang CHECK (thang BETWEEN 1 AND 12),

    -- RB33 (phần kiểm tra được trong 1 dòng): cuối kỳ sau đầu kỳ, tối đa 1 tháng
    CONSTRAINT CK_HoaDon_Ky CHECK (ngayKetThucKy > ngayBatDauKy
                                   AND ngayKetThucKy <= DATEADD(MONTH, 1, ngayBatDauKy)),

    -- RB35 (phần trong 1 dòng): chỉ số >= 0, mới >= cũ
    CONSTRAINT CK_HoaDon_ChiSo CHECK (chiSoDienCu >= 0 AND chiSoDienMoi >= chiSoDienCu
                                  AND chiSoNuocCu >= 0 AND chiSoNuocMoi >= chiSoNuocCu),

    -- Các khoản tiền không âm
    CONSTRAINT CK_HoaDon_Tien CHECK (tienDien >= 0 AND tienNuoc >= 0
                                 AND tienPhong >= 0 AND tienDichVu >= 0),

    -- Quan hệ "Phát sinh" và "Tính giá" (1–n), RB52
    CONSTRAINT FK_HoaDon_HopDong FOREIGN KEY (maHopDong)
        REFERENCES Hop_dong_thue(maHopDong) ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT FK_HoaDon_BangGia FOREIGN KEY (maBangGia)
        REFERENCES Bang_gia(maBangGia) ON DELETE NO ACTION ON UPDATE NO ACTION
);

CREATE INDEX IX_HoaDon_BangGia ON Hoa_don(maBangGia);
CREATE INDEX IX_HoaDon_HanTT   ON Hoa_don(hanThanhToan);  -- lọc hóa đơn quá hạn
Go

-- RB7: bảng giá đã dùng cho hóa đơn thì không sửa đơn giá
-- (phần "không xóa" do FK_HoaDon_BangGia + ON DELETE NO ACTION đảm nhận)
CREATE TRIGGER trg_BangGia_KhoaGiaDaDung ON Bang_gia
AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i
               JOIN deleted d ON d.maBangGia = i.maBangGia
               WHERE EXISTS (SELECT 1 FROM Hoa_don h WHERE h.maBangGia = i.maBangGia)
                 AND (i.donGiaDien <> d.donGiaDien OR i.donGiaNuoc <> d.donGiaNuoc
                      OR i.giaDichVu <> d.giaDichVu))
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50007, N'RB7: Bảng giá đã dùng cho hóa đơn, không được sửa đơn giá.', 1;
    END
END;
GO

CREATE TABLE Thanh_toan (
    maThanhToan    varchar(10)    NOT NULL,
    maHoaDon       varchar(10)    NOT NULL,
    ngayThanhToan  date           NOT NULL CONSTRAINT DF_ThanhToan_Ngay DEFAULT CAST(GETDATE() AS date),
    soTien         decimal(12,0)  NOT NULL,
    hinhThuc       nvarchar(30)   NOT NULL,
    ghiChu         nvarchar(250)  NULL,

    CONSTRAINT PK_ThanhToan PRIMARY KEY (maThanhToan),

    -- RB42: số tiền mỗi lần > 0
    CONSTRAINT CK_ThanhToan_SoTien CHECK (soTien > 0),

    -- RB44: hình thức thanh toán
    CONSTRAINT CK_ThanhToan_HinhThuc CHECK (hinhThuc IN (N'Tiền mặt', N'Chuyển khoản')),

    -- Quan hệ "Được thanh toán" (1–n), RB52
    CONSTRAINT FK_ThanhToan_HoaDon FOREIGN KEY (maHoaDon)
        REFERENCES Hoa_don(maHoaDon) ON DELETE NO ACTION ON UPDATE NO ACTION
);

CREATE INDEX IX_ThanhToan_HoaDon ON Thanh_toan(maHoaDon) INCLUDE (soTien);
GO

-- RB43: tổng các lần đóng của một hóa đơn không vượt tổng tiền hóa đơn
CREATE TRIGGER trg_ThanhToan_KhongVuotTong ON Thanh_toan
AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1
               FROM Hoa_don h
               JOIN (SELECT DISTINCT maHoaDon FROM inserted) i ON i.maHoaDon = h.maHoaDon
               WHERE (SELECT SUM(t.soTien) FROM Thanh_toan t WHERE t.maHoaDon = h.maHoaDon)
                     > h.tongTienHoaDon)
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50043, N'RB43: Tổng số tiền thanh toán vượt quá tổng tiền hóa đơn.', 1;
    END
END;
GO

-- RB30: số đã trả, còn nợ, trạng thái thanh toán, quá hạn
CREATE VIEW vw_HoaDon AS
SELECT h.maHoaDon, h.maHopDong, h.thang, h.nam, h.ngayBatDauKy, h.ngayKetThucKy,
       h.hanThanhToan, h.tongTienHoaDon,
       ISNULL(t.daTra, 0)                    AS soTienDaThanhToan,
       h.tongTienHoaDon - ISNULL(t.daTra, 0) AS soTienConNo,
       CASE WHEN ISNULL(t.daTra, 0) >= h.tongTienHoaDon THEN N'Đã thanh toán'
            WHEN ISNULL(t.daTra, 0) = 0               THEN N'Chưa thanh toán'
            ELSE N'Thanh toán một phần (Còn nợ)' END AS trangThaiThanhToan,
       CASE WHEN CAST(GETDATE() AS date) > h.hanThanhToan
             AND h.tongTienHoaDon - ISNULL(t.daTra, 0) > 0 THEN 1 ELSE 0 END AS laQuaHan
FROM Hoa_don h
LEFT JOIN (SELECT maHoaDon, SUM(soTien) AS daTra
           FROM Thanh_toan GROUP BY maHoaDon) t ON t.maHoaDon = h.maHoaDon;
GO

CREATE TABLE Tai_khoan (
    maTaiKhoan   varchar(10)    NOT NULL,
    tenDangNhap  varchar(50)    NOT NULL,
    matKhauHash  varchar(255)   NOT NULL,
    vaiTro       nvarchar(20)   NOT NULL,
    trangThai    nvarchar(20)   NOT NULL CONSTRAINT DF_TaiKhoan_TrangThai DEFAULT N'Hoạt động',
    ngayTao      datetime       NOT NULL CONSTRAINT DF_TaiKhoan_NgayTao  DEFAULT GETDATE(),
    maChuTro     varchar(10)    NULL,
    maSv         varchar(10)    NULL,

    CONSTRAINT PK_TaiKhoan PRIMARY KEY (maTaiKhoan),

    -- RB46: tên đăng nhập duy nhất
    CONSTRAINT UQ_TaiKhoan_TenDN UNIQUE (tenDangNhap),

    -- RB48: vai trò
    CONSTRAINT CK_TaiKhoan_VaiTro CHECK (vaiTro IN (N'Quản trị viên', N'Chủ trọ', N'Sinh viên')),

    -- RB50: trạng thái tài khoản
    CONSTRAINT CK_TaiKhoan_TrangThai CHECK (trangThai IN (N'Hoạt động', N'Bị khóa')),

    -- RB49: vai trò khớp với khóa liên kết
    CONSTRAINT CK_TaiKhoan_LienKet CHECK (
        (vaiTro = N'Chủ trọ'       AND maChuTro IS NOT NULL AND maSv IS NULL) OR
        (vaiTro = N'Sinh viên'     AND maSv IS NOT NULL     AND maChuTro IS NULL) OR
        (vaiTro = N'Quản trị viên' AND maChuTro IS NULL     AND maSv IS NULL)),

    -- Quan hệ "Có tài khoản" (1–1), RB52
    CONSTRAINT FK_TaiKhoan_ChuTro FOREIGN KEY (maChuTro)
        REFERENCES Chu_nha_tro(maChuTro) ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT FK_TaiKhoan_SinhVien FOREIGN KEY (maSv)
        REFERENCES Sinh_vien(maSv) ON DELETE NO ACTION ON UPDATE NO ACTION
);
go
-- RB51: mỗi chủ trọ / sinh viên tối đa một tài khoản (phía "1" của quan hệ 1–1)
CREATE UNIQUE INDEX UX_TaiKhoan_ChuTro   ON Tai_khoan(maChuTro) WHERE maChuTro IS NOT NULL;
CREATE UNIQUE INDEX UX_TaiKhoan_SinhVien ON Tai_khoan(maSv)     WHERE maSv IS NOT NULL;


GO
CREATE TABLE Chi_tiet_o_ghep (
    maHopDong  varchar(10)   NOT NULL,
    maSv       varchar(10)   NOT NULL,
    vaiTro     nvarchar(50)  NOT NULL,
    ngayVaoO   date          NOT NULL,
    ngayRoiDi  date          NULL,          -- NULL = đang ở

    CONSTRAINT PK_ChiTietOGhep PRIMARY KEY (maHopDong, maSv),

    -- RB54: vai trò
    CONSTRAINT CK_OGhep_VaiTro CHECK (vaiTro IN (N'Người đại diện thuê phòng', N'Người ở ghép')),

    -- RB55 (phần trong 1 dòng): ngày rời >= ngày vào
    CONSTRAINT CK_OGhep_Ngay CHECK (ngayRoiDi IS NULL OR ngayRoiDi >= ngayVaoO),

    -- Quan hệ n–n "Lưu trú", RB52
    CONSTRAINT FK_OGhep_HopDong FOREIGN KEY (maHopDong)
        REFERENCES Hop_dong_thue(maHopDong) ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT FK_OGhep_SinhVien FOREIGN KEY (maSv)
        REFERENCES Sinh_vien(maSv) ON DELETE NO ACTION ON UPDATE NO ACTION
);
GO

-- RB53: một sinh viên chỉ đang ở (ngayRoiDi IS NULL) trong một hợp đồng
CREATE UNIQUE INDEX UX_OGhep_DangO ON Chi_tiet_o_ghep(maSv) WHERE ngayRoiDi IS NULL;

-- RB29 (một phần): mỗi hợp đồng có đúng một người đại diện
CREATE UNIQUE INDEX UX_OGhep_DaiDien ON Chi_tiet_o_ghep(maHopDong)
    WHERE vaiTro = N'Người đại diện thuê phòng';

-- Index khóa ngoại maSv: tra lịch sử thuê của sinh viên
CREATE INDEX IX_OGhep_SinhVien ON Chi_tiet_o_ghep(maSv);
GO

-- RB55 (phần so với hợp đồng) và RB56 (không vượt sức chứa)
CREATE TRIGGER trg_OGhep_KiemTra ON Chi_tiet_o_ghep
AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM inserted i
               JOIN Hop_dong_thue h ON h.maHopDong = i.maHopDong
               WHERE i.ngayVaoO < h.ngayBatDauTinhTien
                  OR (h.ngayTraPhongThucTe IS NOT NULL AND i.ngayRoiDi > h.ngayTraPhongThucTe))
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50055, N'RB55: Ngày vào ở / rời đi nằm ngoài thời gian của hợp đồng.', 1;
    END

    IF EXISTS (SELECT 1
               FROM (SELECT DISTINCT maHopDong FROM inserted) i
               JOIN Hop_dong_thue h ON h.maHopDong = i.maHopDong
               JOIN Phong_tro p     ON p.maPhong   = h.maPhong
               WHERE (SELECT COUNT(*) FROM Chi_tiet_o_ghep o
                      WHERE o.maHopDong = i.maHopDong AND o.ngayRoiDi IS NULL) > p.sucChuaToiDa)
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50056, N'RB56: Số sinh viên đang ở vượt quá sức chứa của phòng.', 1;
    END
END;
GO
-- RB29: người đại diện trong ở ghép phải khớp người đứng tên và ngày bắt đầu của hợp đồng
CREATE TRIGGER trg_OGhep_DaiDienKhopHopDong ON Chi_tiet_o_ghep
AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i
               JOIN Hop_dong_thue h ON h.maHopDong = i.maHopDong
               WHERE i.vaiTro = N'Người đại diện thuê phòng'
                 AND (i.maSv <> h.maSv OR i.ngayVaoO <> h.ngayBatDauTinhTien))
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50029, N'RB29: Người đại diện phải trùng người đứng tên và vào ở từ ngày bắt đầu tính tiền.', 1;
    END
END;
GO