# Hệ thống nhật ký canh tác có nhập liệu bằng giọng nói

Ứng dụng di động (Flutter) giúp nông dân quản lý vườn, ghi nhật ký canh tác, theo dõi chi phí, sản lượng, doanh thu và xem báo cáo theo năm. Người dùng có thể **nói** để điền biểu mẫu nhật ký: giọng nói được nhận dạng (ASR) và hiểu (SLU) để tự điền các trường, người dùng kiểm tra rồi mới lưu.

> Cập nhật lần cuối: 22/11/2026. Xem mục [Tình trạng kiểm thử](#17-tình-trạng-kiểm-thử) trước khi dùng cho báo cáo hoặc triển khai.

## Mục lục

1. [Tính năng](#1-tính-năng)
2. [Kiến trúc tổng thể](#2-kiến-trúc-tổng-thể)
3. [Cấu trúc thư mục](#3-cấu-trúc-thư-mục)
4. [Yêu cầu và công nghệ](#4-yêu-cầu-và-công-nghệ)
5. [Cơ sở dữ liệu MySQL](#5-cơ-sở-dữ-liệu-mysql)
6. [Máy chủ PHP (REST API)](#6-máy-chủ-php-rest-api)
7. [Trang quản trị (web)](#7-trang-quản-trị-web)
8. [Ứng dụng Flutter](#8-ứng-dụng-flutter)
9. [Dịch vụ giọng nói: ASR + SLU](#9-dịch-vụ-giọng-nói-asr--slu)
10. [Mô hình nhận dạng giọng nói (ASR)](#10-mô-hình-nhận-dạng-giọng-nói-asr)
11. [Mô hình hiểu ngôn ngữ nói (SLU)](#11-mô-hình-hiểu-ngôn-ngữ-nói-slu)
12. [Bộ dữ liệu giọng nói](#12-bộ-dữ-liệu-giọng-nói)
13. [Pipeline huấn luyện và đánh giá](#13-pipeline-huấn-luyện-và-đánh-giá)
14. [Cách tính độ chính xác](#14-cách-tính-độ-chính-xác)
15. [Kiểm thử](#15-kiểm-thử)
16. [Bảo mật và quyền riêng tư](#16-bảo-mật-và-quyền-riêng-tư)
17. [Tình trạng kiểm thử](#17-tình-trạng-kiểm-thử)
18. [Xử lý sự cố](#18-xử-lý-sự-cố)
19. [Hạn chế và hướng phát triển](#19-hạn-chế-và-hướng-phát-triển)

---

## 1. Tính năng

**Người dùng (ứng dụng di động)**
- Đăng ký, đăng nhập; xem và sửa hồ sơ cá nhân (tuổi được tính từ ngày sinh).
- Quản lý nhiều vườn: nhóm cây (ngắn ngày hoặc lâu năm), **loại cây chọn từ danh mục**, diện tích, số cây, loại đất, vị trí, trạng thái. Lọc vườn theo nhóm cây và loại cây.
- Nhật ký cho từng vườn, gồm 8 loại: bón phân, tưới nước, làm cỏ, phun thuốc, theo dõi cây trồng, cắt tỉa, hoạt động khác (gieo, trồng dặm, cải tạo đất, phủ gốc...), thu hoạch. Có thể thêm loại mới bằng dữ liệu, không cần sửa mã.
- Mỗi nhật ký có: ngày giờ, ngày kết thúc (làm nhiều ngày), phạm vi công việc (cả vườn, diện tích, luống, hàng, số cây, nhóm cây, cây riêng lẻ), số người, vật tư (kèm thành phần/hoạt chất), chi phí phát sinh (nhân công, thuê thiết bị, nhiên liệu, khác), sản lượng thu hoạch theo phân loại (đạt chuẩn, loại bỏ, hao hụt), ảnh minh chứng, ghi chú.
- Bán hàng: người mua, số lượng, đơn giá, đã thanh toán, còn phải thu; thu nhập khác.
- **Báo cáo theo năm cho từng vườn**: sản lượng, doanh thu, chi phí, công nợ phải thu, lợi nhuận ước tính. Dữ liệu các năm tách biệt, xem lại năm cũ bất cứ lúc nào.
- **Nhập liệu bằng giọng nói**: ghi âm, tạm dừng, gửi; biểu mẫu tự điền; người dùng xem lại và sửa trước khi lưu.

**Quản trị viên (trang web)**
- Quản lý tài khoản (sửa vai trò, khóa/mở, đặt lại mật khẩu, xóa), xem toàn bộ vườn, nhật ký (đầy đủ vật tư, chi phí, sản lượng, ảnh), báo cáo năm của từng vườn, bán hàng.
- Quản lý danh mục cây trồng (thêm, đổi tên, ẩn, sắp xếp, xóa khi không còn vườn nào dùng).
- Thống kê tổng quan theo năm.

**Dữ liệu và mô hình**
- Pipeline dựng bộ dữ liệu giọng nói, huấn luyện ASR (PhoWhisper) và SLU (baseline và mô hình đề xuất), đánh giá và phục vụ qua FastAPI.

## 2. Kiến trúc tổng thể

```
┌──────────────────┐   JSON + token    ┌──────────────────────┐        ┌──────────────┐
│  Ứng dụng Flutter│ ────────────────► │  Máy chủ PHP /v1/... │ ─────► │  MySQL       │
│  (nông dân)      │                   │  (XAMPP / Apache)    │        │ flutter_auth │
└────────┬─────────┘                   └──────────┬───────────┘        └──────────────┘
         │                                        ▲
         │ file âm thanh                          │ JSON + token
         ▼                                        │
┌──────────────────────────┐             ┌────────┴─────────┐
│  Dịch vụ giọng nói       │             │  Trang quản trị  │
│  FastAPI: POST /process  │             │  (HTML + JS)     │
│  ffmpeg → ASR → chuẩn    │             └──────────────────┘
│  hóa → SLU → JSON        │
└──────────────────────────┘
```

Ba nguyên tắc thiết kế:

1. **Máy chủ là nơi quyết định.** Ứng dụng và trang quản trị chỉ thu thập và hiển thị dữ liệu. Máy chủ kiểm tra danh tính, quyền sở hữu và mọi giá trị nhập vào.
2. **Loại nhật ký là dữ liệu, không phải mã.** Biểu mẫu mỗi loại được mô tả bằng bảng `log_types` và `log_fields`; ứng dụng dựng form từ mô tả đó.
3. **Báo cáo được tính, không lưu.** Số liệu năm được tính trực tiếp từ bản ghi (qua các view SQL), nên xem lại năm cũ không làm thay đổi dữ liệu nào.

Dịch vụ giọng nói **không** truy cập cơ sở dữ liệu. Nó chỉ nhận âm thanh và trả JSON; ứng dụng mới là nơi lưu kết quả qua API PHP (cột `input_source = 'voice'` và `transcript` ghi lại nguồn).

## 3. Cấu trúc thư mục

Bố cục gợi ý của kho mã (tên thư mục triển khai ghi trong ngoặc):

```
farm-voice-app/
├── database/
│   ├── schema_v2.sql             # cài mới toàn bộ CSDL (xóa và tạo lại bảng vườn/nhật ký)
│   └── migration_crops.sql       # thêm danh mục cây trồng vào CSDL đã có dữ liệu
├── backend/                      # triển khai thành C:\xampp\htdocs\farm_api
│   ├── config.php                # cấu hình CSDL, khóa JWT, ảnh
│   ├── public/                   # thư mục duy nhất được phép truy cập từ web
│   │   ├── index.php             # cổng vào của API /v1
│   │   ├── api.php               # đăng ký, đăng nhập
│   │   └── .htaccess
│   ├── src/
│   │   ├── Core/                 # Config, Database, Request, Response, Router, Auth
│   │   ├── Controllers/          # Profile, Land, Log, Attachment, Report, Finance, Crop, Admin
│   │   └── Services/             # Check, LogValidator, LogHydrator, AttachmentStore
│   ├── storage/uploads/          # ảnh (chặn truy cập trực tiếp bằng .htaccess)
│   └── admin/index.html          # trang quản trị
├── flutter/lib/                  # mã nguồn ứng dụng (xem mục 8)
├── speech/                       # dịch vụ giọng nói + pipeline (thư mục farmslu_pipeline)
│   ├── farmslu/                  # thư viện: dữ liệu, ASR, SLU, đánh giá, phục vụ
│   ├── app/main.py               # uvicorn app.main:app
│   ├── configs/                  # mẫu cấu hình thí nghiệm
│   ├── scripts/                  # run_pipeline.ps1, run_pipeline.sh
│   └── tests/                    # kiểm thử tự động
└── README.md
```

Bộ dữ liệu giọng nói nằm **ngoài** kho mã (ví dụ ổ `D:\`), cấu trúc ở mục 12.

## 4. Yêu cầu và công nghệ

| Thành phần | Yêu cầu |
|---|---|
| Máy chủ web | XAMPP (Apache có `mod_rewrite`, `AllowOverride All`), PHP 8.0 trở lên (đã thử cấu hình PHP 8.2) |
| CSDL | MySQL (quản lý bằng MySQL Workbench) |
| Ứng dụng | Flutter với Dart 3 trở lên; Android `minSdkVersion 23` |
| Dịch vụ giọng nói | Python 3.10 trở lên, ffmpeg trong `PATH`, GPU khuyến nghị cho huấn luyện |
| Thư viện Flutter | `http`, `flutter_secure_storage`, `record`, `path_provider`, `image_picker` |
| Thư viện Python | `numpy`, `scipy`; huấn luyện: `torch`, `transformers`, `accelerate`, `sentencepiece`; phục vụ: `fastapi`, `uvicorn`, `python-multipart` |

## 5. Cơ sở dữ liệu MySQL

Tên CSDL: `flutter_auth`. Bảng `users` (có sẵn từ phần đăng nhập) cần có thêm hai cột:

```sql
ALTER TABLE users ADD COLUMN role ENUM('user','admin') NOT NULL DEFAULT 'user';
ALTER TABLE users ADD COLUMN is_active TINYINT(1) NOT NULL DEFAULT 1;
UPDATE users SET role = 'admin' WHERE username = 'ten_dang_nhap_cua_ban';  -- tạo quản trị viên đầu tiên
```

### Cài đặt

- **Cài mới:** chạy `database/schema_v2.sql` trong MySQL Workbench. Tập lệnh **xóa và tạo lại** các bảng vườn, nhật ký và những bảng phụ thuộc (không đụng đến `users`, `user_profiles` và danh mục cây trồng). Hãy sao lưu trước nếu đã có dữ liệu.
- **Đã có dữ liệu:** chạy `database/migration_crops.sql` (thêm danh mục cây trồng, giữ nguyên vườn và nhật ký). Các lệnh `ALTER` chỉ chạy một lần.

### Các bảng

| Bảng | Nội dung |
|---|---|
| `users`, `user_profiles` | Tài khoản (vai trò, trạng thái) và hồ sơ cá nhân |
| `crops` | Danh mục cây trồng theo nhóm (`short_cycle`, `perennial_tree`): tên, thứ tự, hiển thị |
| `lands` | Vườn: nhóm cây, `crop_id`, `crop_type` (tên cây chép từ danh mục), diện tích, số cây, trạng thái |
| `log_types`, `log_fields` | Các loại nhật ký và các trường riêng của từng loại (định nghĩa biểu mẫu) |
| `activity_logs` | Một công việc: ngày, giờ, ngày kết thúc, phạm vi, số người, ghi chú, cột JSON `data` chứa các trường riêng |
| `log_materials`, `log_costs`, `harvest_lines`, `log_attachments` | Vật tư, chi phí phát sinh, sản lượng theo phân loại, ảnh |
| `sales`, `other_income` | Doanh thu bán hàng và thu nhập khác |

### Quyết định thiết kế quan trọng

- **Trường riêng lưu bằng JSON.** Thông tin chung (ngày, phạm vi, số người, ghi chú) là cột thật; các trường khác nhau theo loại (phương pháp tưới, mức độ bệnh...) được kiểm tra theo `log_fields` rồi lưu trong cột `data`. Thêm loại nhật ký chỉ cần thêm dòng dữ liệu.
- **Tiền và sản lượng là bảng thật** để SQL cộng được.
- **Cột năm sinh tự động:** `log_year`, `sale_year`, `income_year` do MySQL tính từ ngày của chính bản ghi (cột `GENERATED ... STORED`), không thể lệch với ngày và API không bao giờ ghi vào chúng.
- **Views báo cáo:** `v_land_years`, `v_log_cost_lines`, `v_land_year_costs`, `v_land_year_yield_by_unit`, `v_land_year_sales_by_unit`, `v_land_year_financials`. Mọi view nhóm theo (vườn, năm).
- **Xóa dây chuyền:** xóa người dùng sẽ xóa vườn; xóa vườn xóa nhật ký, bán hàng và bản ghi ảnh. Mã PHP còn xóa cả file ảnh trên đĩa.

### Các loại nhật ký có sẵn

| Mã | Tên | Trường riêng (đánh dấu * là bắt buộc) |
|---|---|---|
| `fertilization` | Bón phân | `method`*, `purpose` (và bắt buộc có ít nhất 1 vật tư) |
| `irrigation` | Tưới nước | `water_source`*, `method`*, `water_amount`, `water_unit`, `equipment` |
| `weeding` | Làm cỏ | `method`*, `target_weeds`, `tools`, `duration_hours` |
| `pesticide` | Phun thuốc | `purpose`*, `target_pests`* (và bắt buộc có ít nhất 1 vật tư) |
| `monitoring` | Theo dõi cây trồng | `observed_diseases`, `severity`*, `plants_inspected`, `recommendation`, `needs_follow_up`, `follow_up_date` |
| `pruning` | Cắt tỉa | `purpose`*, `method`, `branch_types` (chọn nhiều), `branches_cut` |
| `other` | Hoạt động khác | `activity_kind`*, `description` |
| `harvest` | Thu hoạch | `harvest_method`, `maturity_stage` (và bắt buộc có ít nhất 1 dòng sản lượng) |

### Quy tắc báo cáo năm

- Một bản ghi thuộc về **năm của chính ngày ghi trên nó** (ngày nhật ký, ngày bán, ngày thu nhập). Đợt thu hoạch bắt đầu 30/12 tính vào năm bắt đầu. Hàng bán tháng 1 cho vụ năm trước tính vào năm mới.
- Chi phí của nhật ký thu hoạch là **chi phí thu hoạch**; các nhật ký còn lại là **chi phí sản xuất**.
- **Lợi nhuận ước tính = tổng doanh thu − tổng chi phí.** Hàng chưa thu tiền vẫn tính vào doanh thu và hiển thị riêng ở mục "còn phải thu".
- Sản lượng cộng **theo từng đơn vị** (kg và bó không cộng với nhau).
- Chưa có lịch sử thanh toán: chỉ lưu số đã trả; trả muộn sẽ làm giảm công nợ của năm gốc.

## 6. Máy chủ PHP (REST API)

### Cài đặt (XAMPP)

1. Chép thư mục `backend/` thành `C:\xampp\htdocs\farm_api`.
2. Tạo `farm_api\config.php` (chữ thường, ở thư mục gốc, **không** đặt trong `src\Core`):

```php
<?php
return [
    'db' => ['host' => '127.0.0.1', 'port' => 3306, 'name' => 'flutter_auth', 'user' => 'root', 'pass' => 'MAT_KHAU_MYSQL'],
    'jwt_secret'       => 'CHUOI_NGAU_NHIEN_DAI_TREN_32_KY_TU',   // ký token đăng nhập, giữ bí mật
    'cors_origins'     => ['*'],                                   // giới hạn lại khi triển khai thật
    'upload_dir'       => '',                                      // trống = farm_api/storage/uploads
    'max_upload_bytes' => 8 * 1024 * 1024,
];
```

3. Tạo `farm_api\public\.htaccess`:

```
SetEnvIf Authorization "(.*)" HTTP_AUTHORIZATION=$1
<IfModule mod_rewrite.c>
    RewriteEngine On
    RewriteCond %{REQUEST_FILENAME} !-f
    RewriteRule ^ index.php [QSA,L]
</IfModule>
```

4. Tạo thư mục `farm_api\storage\uploads` và đặt `storage\.htaccess` (`Require all denied`) để ảnh chỉ được xem qua API.
5. Kiểm tra: mở `http://localhost/farm_api/public/v1/profile`; kết quả đúng là `{"error":"Unauthenticated"}` (mã 401).
6. Nếu API trả 401 ngay sau khi đăng nhập, Apache đang không chuyển tiêu đề `Authorization`: kiểm tra `.htaccess`, `AllowOverride All`, khởi động lại Apache.

Địa chỉ trên XAMPP: đăng nhập `http://localhost/farm_api/public/api.php`, dữ liệu `http://localhost/farm_api/public/v1/...`.

### Vòng đời một yêu cầu

`.htaccess` → `public/index.php` (autoload, CORS, bộ xử lý ngoại lệ trả 500 chung và ghi chi tiết vào log) → `Router` khớp phương thức và đường dẫn (`{id}` chỉ nhận số) → controller → `Auth` xác định người gọi → kiểm tra dữ liệu → truy vấn có tham số → `Response::json()`.

Mọi lỗi cùng dạng: `{"error": "...", "fields": {"tên_trường": "thông báo"}}`. Mã: 401 chưa đăng nhập, 403 không đủ quyền, 404 không có hoặc không phải của bạn, 409 xung đột, 422 dữ liệu không hợp lệ.

### Xác thực và phân quyền

- Đăng ký: tên đăng nhập 3 đến 50 ký tự (chữ không dấu, số, `_`), mật khẩu từ 8 ký tự, băm bằng `password_hash`.
- Đăng nhập trả `token` (JWT HS256, hiệu lực 7 ngày, chứa mã người dùng) và thông tin người dùng (có `role`). Token **không** chứa vai trò: vai trò và trạng thái khóa luôn đọc lại từ CSDL ở mỗi yêu cầu.
- Gửi `Authorization: Bearer <token>` cho mọi yêu cầu `/v1`.
- Mọi dữ liệu truy vấn theo `user_id` của người gọi; bản ghi không phải của bạn trả 404 (không lộ sự tồn tại). Các route `/v1/admin/*` được bọc kiểm tra quản trị viên.
- Mỗi controller chỉ nhận danh sách trường cho phép, nên máy khách không thể tự đặt `user_id`, `role`, năm hay tên cây.

### Danh sách API (`/v1`)

| Nhóm | Gọi |
|---|---|
| Đăng nhập | `POST api.php` với `action` là `login` hoặc `register` |
| Hồ sơ | `GET`, `PUT /profile` |
| Cây trồng | `GET /crops` (loại đang hiển thị) |
| Vườn | `GET /lands` (lọc `category`, `crop_id`), `POST /lands`; `GET`, `PUT`, `DELETE /lands/{id}` |
| Báo cáo năm | `GET /lands/{id}/years`; `GET /lands/{id}/summary?year=` |
| Loại nhật ký | `GET /log-types` |
| Nhật ký | `GET`, `POST /lands/{id}/logs` (lọc `year`, `type`, `limit`, `offset`); `GET`, `PUT`, `DELETE /logs/{id}` |
| Ảnh | `POST /logs/{id}/attachments` (multipart `file`); `GET`, `DELETE /attachments/{id}` |
| Bán hàng | `GET`, `POST /lands/{id}/sales`; `PUT`, `DELETE /sales/{id}` |
| Thu nhập khác | `GET`, `POST /lands/{id}/other-income`; `PUT`, `DELETE /other-income/{id}` |
| Quản trị | `GET /admin/stats?year=`; `/admin/users` (danh sách, chi tiết, sửa, `POST .../reset-password`, xóa); `/admin/lands` (danh sách, chi tiết, `.../summary`, `.../finance`, xóa); `/admin/logs` (danh sách, xóa); `/admin/crops` (danh sách, thêm, sửa, xóa) |

Các danh sách có tham số `year` chỉ trả dữ liệu của năm đó (mặc định của `summary` là năm hiện tại).

### Lưu một nhật ký (`POST /lands/{id}/logs`)

1. Xác nhận vườn thuộc về người gọi, loại nhật ký tồn tại và đang bật.
2. Kiểm tra trường chung (ngày, giờ, ngày kết thúc không trước ngày bắt đầu, phạm vi, số người, độ dài văn bản).
3. Kiểm tra trường riêng theo `log_fields` (bắt buộc, số, ngày, đúng một lựa chọn, danh sách chọn nhiều). Khóa lạ bị bỏ.
4. Kiểm tra danh sách con (vật tư, chi phí, sản lượng) và các quy tắc nghiệp vụ (bón phân và phun thuốc cần vật tư; thu hoạch cần dòng sản lượng; chỉ thu hoạch mới có dòng sản lượng).
5. Sai thì trả 422 với khóa như `data.method`, `materials[0].name`, `harvest_lines[1].quantity`.
6. Đúng thì mở giao dịch, ghi nhật ký và các dòng con, rồi xác nhận; lỗi thì hoàn tác toàn bộ.

`PUT /logs/{id}` chỉ cần gửi phần thay đổi. Danh sách con (vật tư, chi phí, sản lượng) **có mặt thì thay thế toàn bộ danh sách cũ**, vắng mặt thì giữ nguyên. Ảnh tải lên riêng vì cần mã nhật ký.

### Ảnh

Chỉ nhận JPEG, PNG, WebP (kiểm tra nội dung thật của file, không tin phần mở rộng), tối đa 8 MB mỗi ảnh và 20 ảnh mỗi nhật ký. File lưu trong `storage/uploads/u{user}/l{log}/` với tên ngẫu nhiên; chỉ chủ sở hữu hoặc quản trị viên xem được qua `GET /attachments/{id}`. Ảnh bị xóa khỏi đĩa khi xóa ảnh, nhật ký, vườn hoặc người dùng.

## 7. Trang quản trị (web)

- Địa chỉ: `http://localhost/farm_api/admin/`. Đăng nhập bằng tài khoản có `role = admin`.
- Trang HTML + JavaScript thuần, cùng máy chủ với API nên không cần cấu hình CORS. Token lưu trong `sessionStorage` (mất khi đóng thẻ); toàn bộ dữ liệu hiển thị đều được thoát ký tự HTML; ảnh được tải bằng token và hiển thị qua URL tạm.
- Các mục: **Dashboard** (thống kê chung và theo năm), **Users** (tìm, xem chi tiết, sửa, đặt lại mật khẩu, xóa; chi tiết hiển thị hồ sơ, vườn, nhật ký theo từng loại), **Gardens** (lọc theo nhóm cây và loại cây; trang chi tiết có báo cáo năm, nhật ký, bán hàng), **Crop types** (quản lý danh mục cây trồng), **Activity logs** (lọc theo năm, loại; xem đầy đủ vật tư, chi phí, sản lượng, ảnh).
- Quản trị viên không thể hạ quyền, khóa hoặc xóa chính tài khoản của mình.
- Giao diện hiện bằng tiếng Anh; đơn vị tiền hiển thị đặt ở hằng `CURRENCY` (mặc định `VND`) đầu phần JavaScript.

## 8. Ứng dụng Flutter

### Cài đặt

```
flutter pub add http flutter_secure_storage record path_provider image_picker
```

- Android (`AndroidManifest.xml`): quyền `INTERNET` và `RECORD_AUDIO`; `android:usesCleartextTraffic="true"` khi dùng HTTP trong phát triển; `minSdkVersion 23`.
- iOS (`Info.plist`): `NSMicrophoneUsageDescription`, `NSCameraUsageDescription`, `NSPhotoLibraryUsageDescription`.
- Địa chỉ máy chủ ở `lib/core/api_config.dart`: giả lập Android dùng `10.0.2.2`; điện thoại thật dùng IP LAN của máy chủ (và mở cổng tường lửa).
- Tiền tệ hiển thị ở `lib/core/format.dart` (`Format.currency`, mặc định `VND`).

### Nối với màn hình đăng nhập của bạn

Sau khi đăng nhập thành công: `await TokenStorage.save(result['token']);` rồi mở `HomeScreen(onLogout: logout)`. Trong `main()`: `ApiClient.instance.onUnauthorized = logout;` (xóa token và về màn hình đăng nhập khi máy chủ trả 401). Dùng `ApiConfig.authUrl` trong `AuthService`.

### Cấu trúc `lib/`

```
lib/
├── core/        api_config, api_client (token, JSON, tải ảnh, ApiException), token_storage, format
└── features/
    ├── home/       điều hướng dưới: Vườn | Hồ sơ
    ├── lands/      danh sách (lọc theo nhóm và loại cây), form (chọn loại cây từ danh mục), chi tiết
    ├── logs/       form nhật ký, form động, trình soạn danh sách, ảnh, danh sách theo năm, voice/
    ├── reports/    tổng kết năm
    ├── finance/    bán hàng, thu nhập khác
    └── profile/    hồ sơ
```

Mỗi tính năng theo ba lớp: **model** (lớp dữ liệu, `fromJson`), **repository** (gọi API, trả model), **màn hình** (hiển thị và nhập liệu).

### Luồng màn hình

```
HomeScreen
 ├─ Vườn → LandListScreen → LandDetailScreen (chọn NĂM + 4 tab)
 │            Tổng kết | Nhật ký | Bán hàng | Thông tin
 │            └→ LogFormScreen / SaleFormScreen / IncomeFormScreen
 └─ Hồ sơ → ProfileScreen
```

`LandDetailScreen` giữ năm đang chọn. Ba tab dữ liệu nhận năm và được tạo với khóa chứa năm, nên đổi năm thì mỗi tab tải lại đúng dữ liệu của năm đó. Khi lưu, biểu mẫu trả về năm của bản ghi; nếu khác năm đang xem, ứng dụng báo bản ghi đã vào năm nào.

### Form nhật ký

Dựng từ trên xuống: ô giọng nói, ngày giờ (và ngày kết thúc), phạm vi công việc, số người, các trường riêng (do `DynamicLogForm` dựng từ định nghĩa của máy chủ), vật tư, sản lượng (chỉ thu hoạch), chi phí phát sinh, ảnh, ghi chú. Khi Lưu: kiểm tra tất cả các phần cùng lúc, tạo một yêu cầu, tải ảnh mới lên sau khi có mã nhật ký, rồi đóng. Lỗi 422 từ máy chủ được gắn vào đúng trường (`data.x`).

## 9. Dịch vụ giọng nói: ASR + SLU

### Luồng chạy thực

```
file âm thanh ─► ffmpeg 16 kHz mono ─► ASR ─► chuẩn hóa văn bản ─► SLU ─► kiểm tra giá trị ─► JSON
```

| Bước | Việc làm | Tham số chính |
|---|---|---|
| 1 | Ứng dụng ghi âm WAV 16 kHz mono, gửi `POST /process` | `audio`, `form_type` (mã loại nhật ký đã chọn), `schema` (danh sách trường) |
| 2 | Tiền xử lý: đưa về 16 kHz mono; từ chối bản ghi dài hơn 30 giây hoặc quá ngắn | giới hạn 30 giây của Whisper |
| 3 | ASR (PhoWhisper) | `num_beams=5`, `language=vi`, `max_new_tokens=225`; độ tin cậy = exp(điểm chuỗi) |
| 4 | Chuẩn hóa văn bản | NFC, chữ thường, dấu thanh kiểu mới, bỏ dấu câu và từ đệm, số chữ → số, đơn vị chuẩn |
| 5 | SLU chỉ điền slot của biểu mẫu đã chọn | baseline: gán nhãn BIO; đề xuất: seq2seq, `num_beams=4` |
| 6 | Chuẩn hóa và kiểm tra từng giá trị | giá trị sai bị bỏ, không đoán |
| 7 | Trả JSON | xem dưới |

### Chạy dịch vụ

```
set FARMSLU_DATASET=D:\            :: thư mục có dataset_config.json và metadata/
set FARMSLU_RUN=proposed_model     :: baseline hoặc proposed_model
uvicorn app.main:app --host=192.168.1.5 --port=8000
```

- `GET /health` kiểm tra dịch vụ.
- `POST /process` (multipart: `audio`, `form_type`, `schema`) trả:

```json
{
  "transcript": "hôm nay 4 người nhổ cỏ bằng tay hết 3 tiếng",
  "fields": {"method": "manual", "duration_hours": 3},
  "log_date": "2026-05-01",
  "common": {"log_date": "2026-05-01", "worker_count": 4},
  "lists": {},
  "asr_confidence": 0.91,
  "issues": []
}
```

`fields` là các trường riêng của biểu mẫu; `common` là ngày, giờ, số người, phạm vi; `lists` là vật tư, chi phí, dòng sản lượng (chỉ mô hình đề xuất tạo được). Phần `SluClient` hiện có của ứng dụng đọc `transcript`, `fields` và `log_date`, các khóa khác được bỏ qua.

### Phía ứng dụng

`VoiceRecorderPanel` có bốn trạng thái: chờ, đang ghi, tạm dừng, đang xử lý. Nút Voice input bắt đầu ghi (WAV 16 kHz mono), Pause/Resume điều khiển cùng một bản ghi, Submit dừng và gửi. Kết quả điền vào form; nhật ký được đánh dấu `input_source = voice` kèm transcript. Nếu gửi lỗi, bản ghi được giữ lại và có nút gửi lại; sau khi gửi thành công file âm thanh trên máy bị xóa. Địa chỉ dịch vụ, đường dẫn và tên trường file ở `lib/features/logs/voice/slu_config.dart`.

## 10. Mô hình nhận dạng giọng nói (ASR)

**Mô hình:** PhoWhisper, bản Whisper được tinh chỉnh cho tiếng Việt (kiến trúc Transformer mã hóa-giải mã, đầu vào log-Mel, đoạn tối đa 30 giây, có các cỡ tiny đến large). Mặc định dùng `vinai/PhoWhisper-small`.

Hai cấu hình đối chứng (`experiments/<run>/config.json`, mục `asr`):

| Tham số | `baseline` | `proposed_model` |
|---|---|---|
| Mô hình | `vinai/PhoWhisper-small` | cùng mô hình |
| Tinh chỉnh | không | có |
| Tốc độ học | – | 1e-5 |
| Số epoch | – | 10 |
| Batch, tích lũy gradient | 8 (khi nhận dạng) | 8 và 2 (batch hiệu dụng 16) |
| Warmup | – | 200 bước |
| fp16 | – | bật nếu có CUDA |
| Tăng cường dữ liệu | – | tốc độ 0,9 đến 1,1; SNR 15 đến 35 dB; âm lượng ±6 dB |
| Giải mã | beam 5 | beam 5 |
| Chọn checkpoint | – | WER thấp nhất trên tập kiểm định |
| Hạt ngẫu nhiên | – | 42 |

- Văn bản đích khi huấn luyện là bản chữ đã kiểm duyệt **sau chuẩn hóa** (số và đơn vị chuẩn), nên mô hình học xuất thẳng `2.5 kg` thay vì "hai ký rưỡi".
- Mọi đầu ra ASR đi qua cùng bộ chuẩn hóa trước khi so sánh hay đưa vào SLU.
- Kết quả nhận dạng lưu ở `transcripts/asr_predictions.jsonl` (kèm WER từng câu và độ tin cậy). Một câu có thể có nhiều dòng, phân biệt bằng `model`.

## 11. Mô hình hiểu ngôn ngữ nói (SLU)

**Bài toán:** từ chữ chuẩn và loại nhật ký đã chọn, điền các trường của biểu mẫu (slot) bằng giá trị chuẩn mà ứng dụng lưu: đúng chuỗi lựa chọn, số, ngày ISO, đúng/sai, danh sách. Ý định tương ứng loại nhật ký; mặc định mô hình được cho trước loại nhật ký (điều kiện hóa theo biểu mẫu), nên độ chính xác ý định là 100% theo cách xây dựng và không phản ánh năng lực mô hình.

### 11.1 Baseline: mô hình chung ý định và slot (gán nhãn BIO)

- Kiến trúc: bộ mã hóa `xlm-roberta-base`; đầu phân loại ý định trên token đầu; đầu gán nhãn BIO trên từng token. Mất mát = CE(ý định) + `slot_loss_weight` × CE(slot).
- Vùng slot được gán nhãn rồi quy về giá trị chuẩn bằng bộ ghép giá trị (mục 11.3).
- Suy luận: chặn các nhãn không thuộc biểu mẫu đang chọn.
- Hạn chế: chỉ điền các trường, **không tạo được danh sách** (vật tư, chi phí, sản lượng).

| Tham số | Giá trị |
|---|---|
| Độ dài tối đa | 128 token |
| Epoch, batch | 20, 32 |
| Tốc độ học | 5e-5 (AdamW), weight decay 0,01 (trừ bias và LayerNorm) |
| Lịch | warmup 10% số bước rồi giảm tuyến tính; cắt gradient 1,0 |
| Dropout | 0,1 |
| Dừng sớm | kiên nhẫn 4 epoch |
| Chọn mô hình | điểm = 0,5 × độ chính xác ý định + 0,5 × F1 slot trên tập kiểm định, ở chế độ không cho trước ý định |
| Hạt ngẫu nhiên | 42 |

### 11.2 Mô hình đề xuất: seq2seq sinh JSON

- Một mô hình seq2seq tiền huấn luyện (mặc định `VietAI/vit5-base`) **viết ra biểu mẫu dưới dạng JSON**, gồm cả trường riêng lẫn danh sách (vật tư, chi phí, sản lượng).
- Đầu vào: `loại_nhật_ký | mô tả các trường và lựa chọn hợp lệ | văn bản`. Đầu ra: JSON gọn, khóa sắp xếp ổn định (hoặc dạng phẳng `khóa = giá trị ; ...` nếu bộ tách từ không có dấu ngoặc nhọn, đặt `target_format`).
- Đầu ra luôn được phân tích và **kiểm tra lại theo `slots.json`**: giá trị không hợp lệ bị bỏ, không đoán; danh sách chỉ giữ các mục hợp lệ.
- Trước khi huấn luyện, mã kiểm tra bộ tách từ có biểu diễn được văn bản đích không (một số bộ tách từ kiểu T5 không có `{` `}`) và dừng sớm kèm hướng dẫn nếu không.
- Huấn luyện trên chữ đã kiểm duyệt **cộng chữ do PhoWhisper chưa tinh chỉnh nhận dạng**, để mô hình quen với lỗi nhận dạng thật. Không dùng đầu ra của chính mô hình đã học trên các câu đó (sạch quá mức).

| Tham số | Giá trị |
|---|---|
| Mô hình | `VietAI/vit5-base` (mặc định, có thể thay, ví dụ `vinai/bartpho-syllable`) |
| Độ dài nguồn, đích | 256, 256 |
| Epoch, batch | 30, 16 |
| Tốc độ học | 1e-4, warmup 5%, weight decay 0,01 |
| Giải mã | beam 4 |
| Nguồn dữ liệu huấn luyện | `verified` và `asr:phowhisper-small@pretrained` |
| Chọn mô hình | khớp hoàn toàn biểu mẫu cao nhất trên tập kiểm định |
| Điều kiện hóa theo biểu mẫu | bật (`form_conditioned`) |

### 11.3 Chuẩn hóa văn bản và giá trị (dùng chung cho cả hai mô hình)

**Chuẩn hóa văn bản** (`normalization_rules.json`, bộ chuẩn hóa có tính lũy đẳng: chuẩn hóa hai lần cho kết quả như một lần):

- Unicode NFC; chữ thường; cách đặt dấu thanh thống nhất (kiểu mới: `hòa`, `thúy`); bỏ dấu câu (giữ `.` `,` giữa hai chữ số, `:` giữa giờ, `/` giữa ngày, `%` sau số); bỏ từ đệm (ừm, ờ, à...).
- Số bằng chữ → chữ số: "hai trăm ba mươi lăm" → 235; "mười lăm" → 15; "ba trăm linh năm" → 305; "hai phẩy năm" → 2.5; "hai ký rưỡi" → 2.5 kg; "hai trăm rưỡi" → 250; theo cách nói thường ngày, "một trăm hai" → 120. Số đơn lẻ chỉ đổi khi rõ là số đếm, nên "năm nay", "hai bên", "một ít" giữ nguyên.
- Số viết kiểu Việt: `25.000` → `25000`, `2,5` → `2.5`.
- Đơn vị chuẩn: ký, kí, cân → `kg`; mét khối → `m3`; mét vuông → `m2`... (chỉnh trong `units`).
- Mục `tests` trong file quy tắc chứa các ca kiểm thử; `validate` chạy lại chúng.

**Chuẩn hóa giá trị slot** (`slots.json`, các lựa chọn có danh sách từ đồng nghĩa):

| Kiểu | Cách ghép |
|---|---|
| Chọn một | khớp nguyên cụm; không có thì khớp cụm đồng nghĩa dài nhất có trong câu; cuối cùng khớp gần đúng (`difflib`, ngưỡng 0,85). Ví dụ "bằng tay" → `manual` |
| Chọn nhiều | tách theo dấu phẩy, "và", "với", "cùng" rồi ghép từng phần |
| Số | lấy số đầu tiên sau chuẩn hóa |
| Ngày | "hôm nay", "hôm qua", "hôm kia", "ngày mai", "N ngày trước" (tính từ thời điểm ghi âm); "ngày D tháng M", "D/M/Y" |
| Giờ | "7 giờ 30 sáng", "3 giờ chiều", "2 giờ rưỡi chiều", "07:30" → `HH:MM` |
| Đúng/sai | "không", "chưa" → sai; "có", "đã", "rồi" → đúng |

Danh sách từ đồng nghĩa ban đầu là dữ liệu khởi đầu viết từ hiểu biết chung về cách nói của nhà nông; cần rà soát cùng người ghi nhãn và nông dân trước khi dùng thật.

## 12. Bộ dữ liệu giọng nói

### Cấu trúc thư mục

```
D:\
├── dataset_config.json
├── README.md
├── annotations/    annotation_guidelines.md   utterances.jsonl   annotation_review.jsonl
├── audio/          raw/   processed/
├── metadata/       intents.json   slots.json   slot_status.json   normalization_rules.json
├── splits/         train.jsonl   validation.jsonl   test.jsonl
├── transcripts/    verified_transcripts.jsonl   asr_predictions.jsonl
└── experiments/    baseline/   proposed_model/   evaluation/
```

### Yêu cầu của từng tệp

| Tệp | Nội dung bắt buộc |
|---|---|
| `dataset_config.json` | Phiên bản, ngôn ngữ, thông số âm thanh, tỉ lệ và hạt ngẫu nhiên chia tập, nhóm theo người nói, các trạng thái slot dùng làm nhãn, đường dẫn các thư mục |
| `annotations/annotation_guidelines.md` | Định nghĩa ý định, slot, trạng thái; cách ghi số, đơn vị, ngày; xử lý tự sửa lời, phủ định, nhiều việc một lần nói, âm thanh không rõ |
| `annotations/utterances.jsonl` | Mỗi dòng một câu nói (xem ví dụ) |
| `annotations/annotation_review.jsonl` | Mỗi dòng một câu được ghi nhãn hai lần: các người ghi nhãn và kết quả, bản chốt, trạng thái |
| `audio/raw` | Bản thu gốc, không sửa; tên file trùng `utt_id` |
| `audio/processed` | Bản chuẩn hóa: 16 kHz, mono, PCM 16-bit, cắt im lặng, chuẩn hóa âm lượng |
| `metadata/intents.json` | Mỗi ý định (mã loại nhật ký, thêm `out_of_scope`): mô tả, slot cho phép, slot bắt buộc, câu ví dụ |
| `metadata/slots.json` | Theo từng ý định và nhóm chung: kiểu, các lựa chọn kèm từ đồng nghĩa, đơn vị, bắt buộc |
| `metadata/slot_status.json` | Các trạng thái và ý nghĩa: `explicit`, `implicit`, `negated`, `not_mentioned`, `uncertain` |
| `metadata/normalization_rules.json` | Quy tắc chuẩn hóa văn bản, bảng đơn vị, ánh xạ cụm từ, ca kiểm thử |
| `splits/*.jsonl` | `utt_id`, `speaker_id`, `intent` |
| `transcripts/verified_transcripts.jsonl` | Chữ đã kiểm duyệt: `text_verbatim` (đúng như nói, kể cả từ đệm), `text_normalized` (do công cụ sinh), người kiểm duyệt, cờ |
| `transcripts/asr_predictions.jsonl` | Mỗi dòng: `utt_id`, `model` (nhãn), `text`, `text_normalized`, `confidence`, `wer`, thời điểm |
| `experiments/<run>/config.json` | Cấu hình thí nghiệm (ASR và SLU) |
| `experiments/evaluation/` | Kết quả đánh giá, báo cáo kiểm tra dữ liệu, báo cáo âm thanh |

Ví dụ một dòng `utterances.jsonl`:

```json
{"utt_id":"spk012_s03_0045","audio_raw":"audio/raw/spk012_s03_0045.wav","speaker_id":"spk012","session_id":"s03","recorded_at":"2026-05-01T07:30:00+07:00","noise":"field","region":"south","scenario":"spontaneous","intent":"weeding","slots":{"method":{"value":"manual","text":"bằng tay","status":"explicit"},"worker_count":{"value":4,"text":"4 người","status":"explicit"},"log_date":{"value":"2026-05-01","text":"hôm nay","status":"explicit"}},"lists":{},"annotator_id":"a01","schema_version":"1.0"}
```

- `intent` là mã loại nhật ký của ứng dụng. `value` là giá trị chuẩn; `text` là cụm từ người nói đã dùng; `status` theo `slot_status.json`.
- `lists` chứa `materials`, `costs`, `harvest_lines` (mỗi mục một đối tượng).
- Chỉ các trạng thái `explicit`, `implicit`, `negated` được dùng làm nhãn huấn luyện.

### Quy tắc chuẩn hóa dữ liệu khi xây dựng

- **Âm thanh:** 16 kHz, mono, PCM 16-bit; cắt im lặng (ngưỡng −45 dB, chừa 0,25 giây hai đầu); đưa âm lượng về −23 dBFS (RMS) có giới hạn đỉnh −1 dBFS; **không khử nhiễu** để mô hình học nhiễu thật; loại file ngắn dưới 1 giây hoặc dài trên 30 giây, bị cắt đỉnh trên 1% hoặc quá nhỏ (RMS dưới −50 dBFS), danh sách file bị loại ghi ở `experiments/evaluation/audio_report.json`.
- **Văn bản:** theo mục 11.3; lưu cả bản nói nguyên văn lẫn bản chuẩn hóa.
- **Chia tập:** 80/10/10 theo người nói (không người nào ở hai tập), phân tầng theo ý định, hạt ngẫu nhiên 42; mỗi tập luôn có ít nhất một người nói; cần tối thiểu 3 người nói. Tập kiểm thử cố định, không dùng để chỉnh tham số.
- **Ghi nhãn:** hai người cùng ghi toàn bộ tập kiểm thử và ít nhất 20% phần còn lại; bất đồng do người thứ ba chốt; báo cáo kappa (ý định) và F1 slot giữa hai người.
- **Dữ liệu cá nhân:** giọng nói là dữ liệu cá nhân; cần có đồng ý của người thu âm, dùng mã người nói ẩn danh, thay tên và số điện thoại trong bản chữ bằng `<name>`, `<phone>`.

## 13. Pipeline huấn luyện và đánh giá

### Cài đặt

```
cd speech
pip install -e .                 # công cụ dữ liệu (kiểm tra, chuẩn hóa, âm thanh, chia tập, chỉ số)
pip install -e ".[ml]"           # + huấn luyện (torch, transformers)
pip install -e ".[ml,serve]"     # + dịch vụ web
```

### Thử nhanh bằng dữ liệu giả (không cần GPU)

```
python -m farmslu --dataset sample make-sample --n 160
python -m farmslu --dataset sample build-dataset
python -m unittest discover -s tests
```

Dữ liệu giả chỉ dùng để thử mã (câu theo mẫu, âm thanh là tiếng bíp), **không** dùng để đánh giá chất lượng mô hình.

### Các lệnh

`python -m farmslu --dataset D:\ <lệnh>` (hoặc đặt biến môi trường `FARMSLU_DATASET`):

| Lệnh | Việc làm |
|---|---|
| `init` | Tạo thư mục và tệp khởi đầu còn thiếu (không ghi đè) |
| `init-metadata --log-types-json f.json --force` | Sinh `metadata/*.json` từ kết quả `GET /v1/log-types` của hệ thống thật |
| `make-sample` | Sinh bộ dữ liệu giả |
| `validate` | Kiểm tra mọi tệp; thoát mã 1 nếu có lỗi |
| `normalize` | Ghi `text_normalized` cho bản chữ đã kiểm duyệt |
| `prepare-audio` | `audio/raw` → `audio/processed` |
| `split` | Chia tập theo người nói |
| `agreement` | Kappa và F1 slot giữa các người ghi nhãn |
| `build-dataset` | `normalize` + `prepare-audio` + `split` + `validate` |
| `asr-train`, `asr-predict` | Tinh chỉnh PhoWhisper; sinh bản chữ vào `asr_predictions.jsonl` |
| `slu-train` | Huấn luyện SLU của một thí nghiệm (`baseline_joint` hoặc `seq2seq`, theo cấu hình) |
| `evaluate` | Đánh giá một thí nghiệm trên một tập |
| `compare` | Bảng so sánh mọi kết quả |

`init` **không ghi đè** `config.json` đã có: nếu bạn có sẵn `experiments/proposed_model/config.json`, hãy đối chiếu với `configs/proposed_model.config.json` (cần có mục `asr` và `slu`).

### Thứ tự chạy

`scripts\run_pipeline.ps1 -Dataset D:\` (hoặc `scripts/run_pipeline.sh /duong/dan`) chạy lần lượt:

1. `init`, `build-dataset`, `agreement`.
2. **baseline:** `asr-predict`, `slu-train`, `evaluate` (chữ đã kiểm duyệt và chữ ASR).
3. **proposed_model:** `asr-train`, `asr-predict`, `slu-train`, `evaluate` (hai chế độ).
4. `compare`.

Thứ tự quan trọng: mô hình đề xuất huấn luyện SLU một phần trên chữ do **PhoWhisper chưa tinh chỉnh** nhận dạng (`asr:phowhisper-small@pretrained`), nên phải chạy `asr-predict --run baseline` trước.

Đầu ra: `experiments/<run>/asr/`, `experiments/<run>/slu/` (checkpoint, nhật ký huấn luyện), `experiments/evaluation/<run>__<tập>__<nguồn>/` (`metrics.json`, `errors.jsonl`).

## 14. Cách tính độ chính xác

Mọi chỉ số tính trên tập kiểm thử, sau khi cả bản chữ tham chiếu và bản nhận dạng đều đi qua cùng bộ chuẩn hóa.

**ASR**
- `WER = (S + D + I) / N_từ`, tính gộp toàn tập (S thay thế, D xóa, I chèn). Tách từ theo khoảng trắng, nên với tiếng Việt đây là WER mức âm tiết.
- `CER` tính tương tự ở mức ký tự (có tính khoảng trắng).
- Ví dụ: "bón 3 kg phân" so với "bón 2 kg phân": S = 1, N = 4, WER = 25%.

**SLU** (so sánh giá trị chuẩn, không so sánh chữ)
- Một slot là đúng (TP) khi **cùng tên và cùng giá trị** (số làm tròn 4 chữ số, danh sách so như tập hợp, chuỗi bỏ khoảng trắng và về chữ thường). FP là slot dự đoán không đúng; FN là slot của nhãn chuẩn mà không được dự đoán đúng. Giá trị sai tính cả 1 FP lẫn 1 FN.
- `Precision = TP/(TP+FP)`, `Recall = TP/(TP+FN)`, `F1 = 2PR/(P+R)` (gộp toàn tập, micro).
- Độ chính xác ý định = số câu đúng ý định / tổng số câu.
- **Khớp hoàn toàn biểu mẫu** = tỉ lệ câu đúng ý định và không có FP lẫn FN.
- Ví dụ: nhãn `{method: manual, worker_count: 4, duration_hours: 3}`, dự đoán `{method: manual, worker_count: 5}` cho TP = 1, FP = 1, FN = 2, nên P = 0,5, R = 0,33, F1 = 0,4, khớp hoàn toàn = 0.
- Có bảng theo từng slot, và theo nhóm nhiễu, vùng, loại nhật ký.

**Hai chế độ đánh giá**

```
python -m farmslu --dataset D:\ evaluate --run proposed_model --split test --source verified
python -m farmslu --dataset D:\ evaluate --run proposed_model --split test --source asr
```

- `verified`: đưa chữ đã kiểm duyệt vào SLU, cho cận trên của SLU.
- `asr`: đi hết âm thanh → ASR → SLU, cho kết quả đầu cuối và thêm WER, CER. Hiệu số giữa hai chế độ là mức lỗi ASR lan sang SLU.
- Đo độ chính xác ý định thật cần `--open-intent` với mô hình huấn luyện không điều kiện hóa theo biểu mẫu (`form_conditioned = false`).

**Điều cần nói rõ khi báo cáo**
- Chỉ số hiện tính **trên các trường (slot)**; danh sách vật tư, chi phí, sản lượng chưa được tính vào F1.
- Chưa có khoảng tin cậy hay kiểm định thống kê trong mã. Với tập kiểm thử nhỏ, nên chạy nhiều hạt ngẫu nhiên và tự thêm bootstrap theo câu.
- Các slot chung như ngày dễ đoán đúng và có thể làm F1 cao hơn thực tế; xem bảng theo từng slot.

### Bảng kết quả (điền sau khi chạy)

| Thí nghiệm | Nguồn | WER | CER | Độ chính xác ý định | F1 slot | Khớp hoàn toàn | Số câu |
|---|---|---|---|---|---|---|---|
| baseline | verified | – | – | – | – | – | – |
| baseline | asr | – | – | – | – | – | – |
| proposed_model | verified | – | – | – | – | – | – |
| proposed_model | asr | – | – | – | – | – | – |

## 15. Kiểm thử

**Bộ kiểm thử tự động của pipeline:** `cd speech && python -m unittest discover -s tests` (38 kiểm thử, không cần torch):

| Nhóm | Nội dung |
|---|---|
| Số và chuẩn hóa | 19 ca đổi số chữ sang số (kể cả ca không được đổi), tính lũy đẳng, Unicode, dấu thanh, ca kiểm thử trong file quy tắc |
| Giá trị, ngày giờ, vùng | Ghép lựa chọn theo từ đồng nghĩa, chọn nhiều, số, đúng/sai, ngày tương đối và tuyệt đối, giờ, tìm vùng và nhãn BIO hai chiều |
| Chia tập, chỉ số, định dạng | Không giao nhau giữa các người nói, tỉ lệ, tính xác định, mỗi ý định có trong tập huấn luyện, người nói chỉ có một ý định, quá ít người nói gây lỗi rõ ràng; WER, CER, F1, kappa; đọc và kiểm tra đầu ra mô hình (JSON và dạng phẳng, giá trị sai bị bỏ) |
| Luồng dữ liệu đầu cuối | Sinh dữ liệu giả, dựng bộ dữ liệu, âm thanh đúng chuẩn, kiểm tra dữ liệu đạt, không rò rỉ người nói, mọi slot tìm thấy trong chữ, bộ ghép giá trị khôi phục nhãn chuẩn với F1 ít nhất 0,97, bộ kiểm tra bắt được lỗi chèn cố ý và rò rỉ người nói |

**Kiểm tra dữ liệu thật:** `validate` kiểm tra định dạng JSON, mã câu trùng, ý định và slot so với siêu dữ liệu, giá trị hợp lệ, vùng nằm trong văn bản, trạng thái, file âm thanh có và đúng định dạng, độ dài, chồng lấn và rò rỉ người nói giữa các tập, ca kiểm thử chuẩn hóa. Báo cáo ở `experiments/evaluation/validation_report.json`.

**Kiểm thử thủ công nên làm (chưa có tự động):**
- Chạy thử huấn luyện 1 epoch trên vài chục câu; thử quá khớp 20 câu (mất mát phải giảm gần 0).
- Thí nghiệm so sánh: baseline với đề xuất; ASR có và không tinh chỉnh; có và không có chữ nhận dạng khi huấn luyện SLU; có và không điều kiện hóa theo biểu mẫu; JSON và dạng phẳng; các cỡ PhoWhisper.
- Dịch vụ:

```
curl http://192.168.1.5:8000/health
curl -X POST http://192.168.1.5:8000/process -F "audio=@mau.wav" -F "form_type=weeding"
```

- API: dùng Postman theo thứ tự đăng nhập → tạo vườn → tạo nhật ký → tải ảnh → tạo bán hàng → `GET /lands/{id}/summary?year=`.
- Với người dùng: tỉ lệ trường bị sửa lại, thời gian điền so với gõ tay.

## 16. Bảo mật và quyền riêng tư

**Đã có:** câu lệnh SQL có tham số; kiểm tra quyền sở hữu mọi bản ghi; vai trò đọc từ CSDL mỗi yêu cầu; danh sách trường cho phép; kiểm tra chặt dữ liệu; mật khẩu băm; token ký và có hạn; ảnh kiểm tra nội dung thật, tên ngẫu nhiên, nằm ngoài đường truy cập trực tiếp; lỗi 500 chỉ trả thông báo chung; trang quản trị thoát ký tự HTML.

**Cần làm trước khi triển khai thật:**
- Dùng HTTPS cho cả API và dịch vụ giọng nói (hiện lưu lượng giọng nói đi bằng HTTP trong mạng nội bộ).
- Thêm giới hạn số lần đăng nhập sai; rút ngắn thời hạn token và thêm làm mới token.
- Dùng mật khẩu CSDL mạnh, lấy cấu hình từ biến môi trường, không đưa `config.php` lên kho mã; hạn chế `cors_origins`.
- Di chuyển thư mục ảnh ra ngoài thư mục web.
- Yêu cầu token ở dịch vụ giọng nói để chỉ người đã đăng nhập mới gọi được.
- Giọng nói là dữ liệu cá nhân: xin đồng ý, ẩn danh, xóa bản ghi âm sau khi xử lý (ứng dụng đã xóa file tạm sau khi gửi), chỉ lưu bản chữ.

## 17. Tình trạng kiểm thử

| Thành phần | Tình trạng |
|---|---|
| Công cụ dữ liệu Python (chuẩn hóa, âm thanh, chia tập, kiểm tra, chỉ số, đọc đầu ra mô hình) | 38 kiểm thử tự động, đều đạt |
| Huấn luyện ASR, SLU baseline, SLU seq2seq, nhận dạng và dịch vụ FastAPI | **Chưa được chạy** (môi trường viết mã không có torch, GPU). Mã viết theo giao diện Hugging Face; lần chạy đầu có thể cần chỉnh nhỏ theo phiên bản thư viện. Bắt đầu bằng tập con nhỏ và 1 epoch |
| API PHP | Chưa chạy thử; mới kiểm tra cân bằng ngoặc. Cần chạy bằng Postman theo mục 15 |
| Ứng dụng Flutter | Chưa biên dịch; mới kiểm tra cân bằng ngoặc và các `import` |
| Trang quản trị | Đã kiểm tra cú pháp JavaScript; chưa chạy với API thật |
| Số liệu độ chính xác của mô hình | **Chưa có**: cần chạy trên dữ liệu thật của bạn |
| Danh sách từ đồng nghĩa trong `slots.json` | Dữ liệu khởi đầu, chưa được người ghi nhãn rà soát |
| Mô hình mặc định `VietAI/vit5-base` | Chưa kiểm chứng; mã có bước kiểm tra bộ tách từ và báo lỗi sớm |

## 18. Xử lý sự cố

| Triệu chứng | Nguyên nhân thường gặp và cách xử lý |
|---|---|
| 401 ngay sau khi đăng nhập | Apache không chuyển tiêu đề `Authorization`. Kiểm tra `.htaccess`, `AllowOverride All`, khởi động lại Apache; `Auth.php` có dự phòng `getallheaders()` |
| Trang 404 của Apache ở `/v1/...` | Chưa bật `mod_rewrite` hoặc `AllowOverride`. Thử `/public/index.php/v1/profile` để loại trừ |
| JSON `Route not found` | URL tới được bộ định tuyến nhưng không có route khớp: kiểm tra đường dẫn và phương thức |
| `Internal server error` chung | Xem `C:\xampp\apache\logs\error.log`; lỗi thật được ghi ở đó |
| `Class ... not found` | Sai tên tệp, thư mục hoặc namespace. Tệp `src/Core/Config.php` (lớp) khác với `config.php` ở thư mục gốc (cấu hình); trên Windows chữ hoa chữ thường không phân biệt nên không để hai tệp trùng tên trong cùng một thư mục |
| `Table ... doesn't exist` | Chưa chạy `schema_v2.sql` hoặc `migration_crops.sql` |
| Ứng dụng không tới được máy chủ | Giả lập dùng `10.0.2.2`; điện thoại thật dùng IP LAN và mở tường lửa; Android cần `usesCleartextTraffic` khi dùng HTTP |
| Không tải được ảnh | Không phải JPEG, PNG, WebP; vượt 8 MB; hoặc vượt `upload_max_filesize` và `post_max_size` trong `php.ini` |
| Ghi âm không chạy | Chưa cấp quyền micro; thiếu `RECORD_AUDIO` trong manifest |
| Giọng nói trả lỗi | Dịch vụ chưa chạy hoặc khác mạng Wi-Fi; kiểm tra `slu_config.dart`; bản ghi dài hơn 30 giây bị từ chối |
| `ML libraries are missing` | Chưa cài `pip install -e ".[ml]"` |
| `tokenizer cannot represent these characters` | Bộ tách từ của mô hình seq2seq không có ký tự JSON: đặt `target_format` là `flat` hoặc đổi mô hình |
| `need at least 3 speakers` | Dữ liệu có quá ít người nói để chia ba tập theo người nói |

## 19. Hạn chế và hướng phát triển

- Ứng dụng cần mạng; chưa có chế độ ngoại tuyến.
- Token sống 7 ngày, không làm mới; lưu lượng HTTP trong phát triển.
- Chưa có lịch sử thanh toán, chưa quy đổi đơn vị (kg và bó), năm của bản ghi theo ngày của chính nó.
- Giọng nói: mỗi lần nói một hoạt động; mô hình baseline không tạo được danh sách; chưa nhận dạng liên tục (streaming); chưa chạy trên thiết bị; tên loại nhật ký và nhãn trường trong CSDL bằng tiếng Anh, một số màn hình ứng dụng và trang quản trị còn tiếng Anh.
- Chỉ số mới tính trên slot, chưa có khoảng tin cậy.
- Hướng mở rộng: trang quản lý loại nhật ký và trường ngay trên web, nhãn tiếng Việt cho loại nhật ký, khoảng tin cậy bootstrap và F1 cho danh sách, học chủ động để chọn câu cần ghi nhãn, thích nghi theo vùng, hỏi lại khi độ tin cậy thấp, mô hình ngôn ngữ lớn tinh chỉnh bằng LoRA, dùng giá trị người dùng sửa lại làm dữ liệu huấn luyện (khi có đồng ý), giấy phép sử dụng (chưa chọn).
