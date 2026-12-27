@echo off
REM =====================================================================
REM  Cai dat CSDL [QLPT-CSN] - Do an CSN Quan ly nha tro sinh vien
REM  Chay lan luot cac script trong src\database bang sqlcmd.
REM  Cach dung:  cai_dat.bat [ten_server]
REM     vi du:   cai_dat.bat
REM              cai_dat.bat .\SQLEXPRESS
REM  Mac dinh server la localhost, dang nhap bang Windows Authentication.
REM =====================================================================
chcp 65001 >nul
setlocal
set "SERVER=%~1"
if "%SERVER%"=="" set "SERVER=localhost"
set "SRC=%~dp0..\src\database"

where sqlcmd >nul 2>nul
if errorlevel 1 (
    echo Khong tim thay sqlcmd. Hay cai SQL Server Command Line Utilities hoac chay bang SSMS theo setup\HUONG_DAN_CAI_DAT ^(DOC TRUOC KHI CAI DAT^).md
    exit /b 1
)

echo [1/4] Tao CSDL [QLPT-CSN] tren %SERVER% ...
sqlcmd -S "%SERVER%" -E -C -b -Q "IF DB_ID('QLPT-CSN') IS NOT NULL RAISERROR('CSDL QLPT-CSN da ton tai. Xoa bang DROP DATABASE [QLPT-CSN] roi chay lai.',16,1); ELSE CREATE DATABASE [QLPT-CSN] COLLATE Vietnamese_CI_AS;"
if errorlevel 1 exit /b 1

echo [2/4] Tao bang, rang buoc, index, trigger, view ...
sqlcmd -S "%SERVER%" -E -C -f 65001 -i "%SRC%\CautrucBang.sql"
if errorlevel 1 exit /b 1

echo [3/4] Nap du lieu mau ...
sqlcmd -S "%SERVER%" -E -C -f 65001 -i "%SRC%\du_lieu_mau_20-11.sql"
if errorlevel 1 exit /b 1

echo [4/4] Tao 7 thu tuc nghiep vu ...
sqlcmd -S "%SERVER%" -E -C -f 65001 -i "%SRC%\thu_tuc_luu_tru_va_truy_van_nghiep_vu.sql"

echo.
echo Xong. Mo src\database\demo_25_cau.sql trong SSMS de chay 25 cau truy van demo.
endlocal
