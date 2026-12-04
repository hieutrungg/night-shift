# Kế hoạch phát triển màn và asset Night Shift

> **Trạng thái:** kế hoạch này đã hoàn thành từ bản `0.9.x` (Văn phòng → Kho trung chuyển → Xưởng may). Bản hiện tại là `0.17.0`; lộ trình đang theo nằm ở [ROADMAP_AFTER_0_9_1.md](ROADMAP_AFTER_0_9_1.md). Giữ file này để tra thiết kế gốc của hai màn và hai quái.

Mục tiêu đề xuất cho `0.9.0` là một hợp đồng dẫn đội qua ba địa điểm theo thứ tự **Văn phòng → Kho trung chuyển → Xưởng may**. Giữ hợp đồng ba ca, quỹ chung, cửa hàng vật tư và vòng đi xe hiện có. Mỗi ca đặt ra một kiểu phối hợp riêng. Phạm vi dự kiến là hai màn mới một tầng, hai quái vật hiện hình, một bảng điều phối trên xe và một bộ asset công nghiệp dùng chung.

`0.8.0` có một scene văn phòng với bố cục thay đổi theo ca, hai mối đe dọa và chế độ solo offline. Mã tải màn hiện gắn với scene văn phòng. Một hợp đồng đi qua nhiều scene cần định danh màn và xác nhận đúng màn trước khi spawn. [Lộ trình sau MVP](LETHAL_COMPANY_DESIGN_RESEARCH.md#c-lộ-trình-sau-mvp) · [Mã tải màn](../core/net.gd) · [Quy ước dự án](CONVENTIONS.md)

## Thiết kế ba màn

| Ca | Màn và mối đe dọa chính | Quyết định của đội |
| --- | --- | --- |
| 1 | **Văn phòng cũ · Ma-nơ-canh**. Giữ biến thể cửa, lối tắt và cách bố trí đồ. Xe đẩy kiểm kê tiếp tục là nguy cơ cục bộ. | Chia người giữ ánh nhìn và người mang hàng. Khi cần qua vạch xe đẩy, đổi người giữ nút reset. |
| 2 | **Kho trung chuyển · Hàm Cân**. Một tầng, khoảng 8–10 khu. Làn kiểm hàng ngắn xuyên qua dãy pallet tới bến. Đường vòng qua phòng kiểm hàng rộng đủ cho đồ cồng kềnh. | Dùng món rẻ dụ Hàm Cân để người mang kiện nặng vượt làn, hoặc chấp nhận đi vòng. Món bị giật vẫn có thể lấy lại ở ô hàng giữ. |
| 3 | **Xưởng may cuối ca · Áo Lộn Mặt**. Một tầng, khoảng 9–11 khu, nối phòng cắt, dãy máy may, kho vải và khu đóng gói. Hai cửa chuyển hàng có ký hiệu cố định. | Đối chiếu dấu cửa trống trước khi mở lối tắt. Người mang hàng có thể theo đường vòng nếu Áo Lộn Mặt đang chắn đường. |

Mỗi màn mới có một bố cục dựng tay và giữ nhịp 15 điểm đồ thường, 2 điểm đồ cồng kềnh làm mốc cân bằng ban đầu. Ma-nơ-canh và Xe đẩy kiểm kê xuất hiện ở Văn phòng. Chốt giá trị từng món sau khi đo quãng đường và lượng hàng có thể lấy được. Mục tiêu hợp đồng tiếp tục được tính từ ca 1, nên nguồn đồ ở ca 2 và 3 phải đủ để một đội còn cơ hội bù khi ca đầu thu ít.

## Quái vật ở hai màn mới

### Hàm Cân

- **Ngoại hình.** Thân thấp bốn chân cuốn dây đai pallet. Phía trước là hai càng dẹt khép vào nhau. Nó nằm ép sát vách kệ, rồi chống hai chân trước lên khi phát hiện một kiện hàng.
- **Luật săn.** Nó chú ý đến món đang được mang qua vạch hoặc món vừa bị ném vào làn. Khi chọn một món, nó quay cả thân về phía món đó, gõ hai càng xuống sàn rồi mới lao. Nếu món rơi xuống sau khi bị nhắm, nó vẫn lao về phía món. Nó giật kiện về ô hàng giữ và có thể hạ người đứng ngay trong cú ngoạm.
- **Cách đối phó.** Một người ném món rẻ vào làn để dụ nó, người kia chờ lúc nó kéo mồi đi rồi chuyển kiện nặng. Solo có thể tự gài mồi hoặc đi vòng. Ô hàng giữ có đường tiếp cận để đội lấy lại kiện mà không phải băng qua làn lần nữa.

### Áo Lộn Mặt

- **Ngoại hình.** Một thân vải hẹp với bốn cánh tay gập sát sườn. Khi rình, nó bám dọc khung cửa và ép phẳng thân, để lộ một đường chỉ sẫm chạy giật từng nhịp. Một tay giữ biển mũi tên giả. Khi lao ra, bốn tay bung khỏi khung và kéo cả thân lướt sát sàn.
- **Luật săn.** Nó luân phiên bám một trong hai cửa chuyển hàng. Biển nó cầm chỉ về tay nắm ngay bên dưới. Khi ai đó thử mở cửa nó đang bám, đường chỉ căng lên và phát tiếng vải rách trước khi nó đuổi theo một đoạn ngắn. Sau cuộc đuổi, nó trở về khu cửa. Cửa còn lại dẫn qua lối tắt có hẹn giờ.
- **Cách đối phó.** Bạn ở trong đọc được mũi tên, đồng đội ở ngoài có thể kiểm tra khung nào có đường chỉ động và gọi ký hiệu dập nổi của cửa trống. Solo nhìn hai khung từ ô quan sát ở đầu hành lang hoặc đi vòng. Tuyến vòng luôn dẫn tới xe.

## Cảm hứng và cách đưa vào game

- Video **Bí Ẩn Quái Vật Sau Bức Tường** của Phân Tích Game trình bày nhiều sinh vật theo nhóm trong nhà và ngoài trời. Mô tả video ghi phạm vi đến Update 40. Hướng áp dụng cho Night Shift là cho mỗi quái một dáng dễ nhận ra, một chuyển động báo trước và một tình huống phối hợp riêng. [Video tiếng Việt](https://www.youtube.com/watch?v=cwY2OwqXDLA)
- **Khủng Bố Sống Lại** gợi cách người chơi quan sát được điều kiện kích hoạt. Ở Kho, đội có thể đứng yên ngoài làn, thấy Hàm Cân bỏ qua mình rồi quay hẳn thân về phía kiện vừa lăn vào. [Thần Bí Phục Tô trên Shuqi](https://t.shuqi.com/book/9111512.html) · [Tóm tắt quy luật trong truyện](https://bkso.baidu.com/item/%E7%A5%9E%E7%A7%98%E5%A4%8D%E8%8B%8F/23574246)
- **Vô Hạn Khủng Bố** gợi việc phải học luật khác nhau qua từng lượt. Phiếu ca ở Kho có thể ghi “Khu kiểm hàng chỉ nhận kiện còn nằm trong làn.” Cảnh con quái kéo kiện đi cho câu đó một nghĩa khác. [Phân tích cấu trúc các màn trên China Writers](https://www.chinawriter.com.cn/n1/2025/0515/c404027-40480337.html)
- **Đạo Quỷ Dị Tiên** gợi cảm giác hai người nhìn cùng một nơi và rút ra kết luận khác nhau. Trong Xưởng, người ở trong thấy mũi tên trên tấm biển, người đứng lệch góc thấy bàn tay đang cầm nó. [Giới thiệu Đạo Quỷ Dị Tiên trên Qidian](https://www.qidian.com/book/1031794030/?source=m_jump)

## Điều phối và tải màn

- **Bảng ca trên xe** hiển thị tên địa điểm, tên khu, trạng thái mạch đèn và thời gian còn lại. Có ba tín hiệu kèm chữ và âm ngắn là **Tập kết**, **Cần người hỗ trợ** và **Rút về xe**. Người trực điều khiển một mạch đèn tại điểm bàn giao của màn. Solo có nút hẹn giờ ngay tại khu đó.
- **Đổi màn theo hợp đồng** giữ đường dọn vòng hiện có. Host chọn `level_id` theo ca, gửi mã màn, phiên bản, seed, thông tin bố cục và mã kiểm tra. Mỗi máy xác nhận đúng mã màn và bố cục đã dựng trước khi host spawn. Dùng danh mục màn có sẵn trong game để ánh xạ mã sang scene. Kiểm tra danh mục và quy tắc kết nối đường đi theo từng màn.
- **Trạng thái theo ca** gồm tín hiệu, mạch đèn, pha và vị trí quái, kiện bị giữ và cửa chuyển hàng. Host quyết định mục tiêu, đường đi, cú ngoạm và kết quả tương tác. Khi Hàm Cân giật món, host chuyển quyền giữ và giữ nguyên mã món. Các máy thấy cùng vị trí quái, cùng tấm biển, cùng cửa bị bám và nhận cùng tín hiệu báo lao. Cửa chuyển hàng chờ đến khi khe cửa hết người và đồ mới đóng. Quỹ, chỉ tiêu và vật tư tiếp tục đi theo hợp đồng.

## Danh sách asset cần sản xuất

| Gói | Số lượng đề xuất | Nội dung và cách làm |
| --- | --- | --- |
| Kết cấu công nghiệp dùng chung | 6 mô-đun | Tường, sàn, trần, khung cửa, lan can, đèn tuýp. Dựng bằng mesh Godot và vật liệu dùng chung. Dùng lại bãi xe, xe và cửa sẵn có ở các vị trí phù hợp. |
| Đồ cảnh kho | 5 mẫu | Kệ pallet, pallet có hàng, con lăn, bàn kiểm hàng, cọc chắn bến. Dùng số bến và đường kẻ sàn để báo ranh giới, ô chờ và ô hàng giữ. |
| Đồ cảnh xưởng | 5 mẫu | Bàn máy may, bàn cắt, giá cuộn vải, bàn đóng gói, cửa chuyển hàng có đèn đếm. Giá vải tạo mốc nhìn từ cửa và phải nhường hành lang vận chuyển. |
| Quái vật | 2 mẫu có hoạt ảnh | Hàm Cân có tư thế nép, bò, gõ càng, lao và kéo hàng. Áo Lộn Mặt có tư thế bám, thò biển, bung tay, đuổi và rút về. Dựng thân thành các phần có khớp xoay, kiểm dáng với đèn pin trong màn thật. |
| Đồ nhặt ở kho | 4 loại | Máy quét mã, cân để bàn, hộp linh kiện và một kiện phụ tùng cồng kềnh. Mỗi mẫu có tên dịch, giá trị, khối lượng và kích thước va chạm. |
| Đồ nhặt ở xưởng | 4 loại | Hộp cữ may, bộ mô-tơ máy may, hộp suốt chỉ và một thùng vải cồng kềnh. Làm rõ hình dáng món hai tay khi nhìn bằng đèn pin. |
| Bảng ca và biển chỉ dẫn | 1 bảng ca, 1 bộ biển | Ba biểu tượng tín hiệu, tên khu, mã cửa dập nổi, biển cầm tay của Áo Lộn Mặt, ký hiệu lối xe và điểm bàn giao. Dùng ký hiệu kèm chữ `en`/`vi` và trạng thái sáng tối dễ phân biệt. |
| Âm thanh | 2 lớp âm nền, 5 âm báo mới | Tiếng vọng kim loại và tiếng gió, tiếng gõ càng và kéo kiện, tiếng vải cọ và xé, nhịp báo cửa sắp đóng. Tín hiệu bảng ca tái dùng âm bíp sẵn có. Đi qua `Sfx`. Các pha quái có báo hiệu bằng chuyển động nhìn thấy được. |

Dựng các mẫu mới bằng primitive, vật liệu và âm tổng hợp trong Godot, phối với asset đã có trong repo. Nếu cần asset bên ngoài, trình mẫu và giấy phép trước khi tải hoặc thêm. Asset được duyệt có tên, tác giả, liên kết và giấy phép trong `CREDITS.md`. [Danh mục asset hiện có](../CREDITS.md)

## Thứ tự triển khai Waterfall

| Thứ tự | Ước lượng | Đầu ra cần hoàn tất trước bước sau |
| --- | --- | --- |
| 1. Chốt thiết kế | 2–3 ngày công | Sơ đồ hai màn có đường đi/về, vị trí xe, điểm đồ, vùng nguy hiểm và kích thước thông thủy theo món lớn nhất. Chốt danh mục asset và tín hiệu. |
| 2. Xây phần dùng chung | 4–5 ngày công | Danh mục màn, đổi scene qua hợp đồng, mã kiểm tra liên máy, bảng ca và mạch đèn có phương án solo. |
| 3. Dựng Kho trung chuyển | 7–11 ngày công | Greybox hoàn chỉnh, tuyến vòng, vị trí đồ, làn gài mồi, ô hàng giữ và toàn bộ hành vi của Hàm Cân. |
| 4. Dựng Xưởng may cuối ca | 8–12 ngày công | Greybox hoàn chỉnh, khu đóng gói, hành vi bám cửa và truy đuổi của Áo Lộn Mặt, cửa chuyển hàng có hẹn giờ và tuyến vòng. |
| 5. Tích hợp asset | 6–7 ngày công | Hoàn thiện hai mẫu quái và hoạt ảnh, gắn biển, vật liệu và âm thanh. Hoàn tất danh mục đồ, va chạm, ánh sáng và nội dung tiếng Anh/Việt. |
| 6. Kiểm thử và sửa lỗi | 4–6 ngày công | Chạy trọn tuyến offline và qua ENet, chơi thử Radmin, xử lý lỗi và đóng bản Windows. |

Dự trù **31–44 ngày công**, khoảng **6–9 tuần cho một người**, gồm kiểm thử cuối đợt. Mốc thời gian giả định tái sử dụng xe, vật liệu và logic nhặt đồ hiện có. Nếu cần thu gọn để ra bản sớm, ưu tiên Kho trung chuyển và lùi Xưởng may sang bản sau. Khi đó hợp đồng chạy **Văn phòng với ma-nơ-canh → Kho với Hàm Cân → Văn phòng với Xe đẩy kiểm kê làm nguy cơ chính**.

## Tiêu chí nghiệm thu cuối đợt

- **Đường đi và độ khó.** Kiểm mọi điểm đồ về được xe. Mang đủ hai món cồng kềnh qua từng tuyến bắt buộc. Kiểm đường ma-nơ-canh trong Văn phòng, đường đi lấy lại hàng trong Kho và trường hợp cửa Xưởng sắp đóng khi đang có người hoặc đồ đi qua. Solo đi hết cả ba ca.
- **Đổi màn và kinh tế.** Chạy smoke test cũ và hợp đồng đủ ba ca với một host và ba client. Thử hai món cùng vào làn, thả đồ lúc Hàm Cân lao, rời trận khi quái đã chọn mục tiêu và hai người chạm cửa Áo Lộn Mặt đang bám. Đối chiếu vị trí quái, chủ thể đang giữ món, cửa, quỹ và vật tư giữa các máy. Thử client tải chậm và thao tác gửi từ ca cũ.
- **Đọc tín hiệu trong trận.** Chạy `en` và `vi`, kể cả khi tắt âm thanh. Tổ chức một lượt hai người và một lượt ba đến bốn người qua Radmin. Sau tối đa hai lần gặp mỗi quái, hỏi người mới dấu hiệu nào báo cú lao và họ đổi cách đi ra sao. Ghi lại ít nhất một lần gài mồi có phối hợp và một lần đồng đội gọi đúng cửa trống.
- **Bản Windows.** Chạy bản export trên máy khác và đi qua hai lần đổi màn. Kiểm tra các tín hiệu, nội dung hai ngôn ngữ và file giấy phép trong gói.
