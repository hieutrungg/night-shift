# Lộ trình Night Shift sau bản 0.9.1

Các phase sắp tới bắt đầu ở [Waterfall sau bản 0.16.0](#waterfall-sau-bản-0160).

Bản `0.9.1` đã có hợp đồng ba ca qua Văn phòng, Kho trung chuyển và Xưởng may, với solo offline và co-op 2–4 người. Bản Windows, kiểm thử đường mang đồ và hồi quy ENet trên cùng máy đã có kết quả. Kế hoạch hiện còn bước điều phối trên xe và buổi chơi thử Radmin. Ưu tiên bản `0.10.0` cho hai việc đó để biết đội có thực sự phối hợp được trong các màn đã dựng. [Lộ trình sau MVP](LETHAL_COMPANY_DESIGN_RESEARCH.md#c-lộ-trình-sau-mvp) · [Kế hoạch ba màn](NEXT_RELEASE_PLAN.md) · [Checklist MVP](MVP_PLAN.md#checklist-chơi-thử-mỗi-lần)

## Bản 0.10.0 với bảng điều phối trên xe

Một người có thể ghé xe hỗ trợ đội trong lúc nhận hàng hoặc chuẩn bị rút, rồi quay lại khu làm việc. Bảng ca hiện địa điểm, thời gian, tên các khu chính và trạng thái mạch đèn bàn giao. Đồng hồ, tổng hàng và trạng thái đội dùng dữ liệu sẵn có. Ba nút **Tập kết**, **Cần hỗ trợ** và **Rút về xe** gửi tín hiệu kèm khu, chữ và âm ngắn. Tín hiệu vẫn đọc được khi tắt âm thanh.

| Màn | Khu đặt đèn bàn giao | Tình huống cần thử |
| --- | --- | --- |
| Văn phòng | Sảnh gần đường ra xe | Người trực bật đèn để đồng đội thấy lối ra và giữ ma-nơ-canh trong tầm nhìn ở đoạn sảnh. |
| Kho trung chuyển | Điểm chờ sát lối vòng | Đội thấy mốc trong lúc một người nhử Hàm Cân và người còn lại chuyển kiện nặng. |
| Xưởng may | Góc quan sát hai cửa chuyển hàng | Đội đọc ký hiệu A/B và báo cửa trống trước khi đưa thùng vải qua. |

Mỗi màn thử **một mạch đèn** bật trong khoảng **12 giây**, có hồi **20 giây**. Đây là thông số khởi điểm để cân bằng, điều chỉnh sau khi đo đường di chuyển. Solo dùng công tắc hẹn giờ ở điểm bàn giao. Ở Xưởng, đèn giúp quan sát quái và ký hiệu cửa từ vị trí an toàn. Quyết định mở cửa vẫn nằm ở người tại chỗ.

Hạng mục asset gồm một mẫu bảng gắn trên xe, một công tắc hẹn giờ dùng chung, ba biểu tượng tín hiệu và biển tên cho các khu được chọn. Dùng lại đèn, âm báo và kiểu biển hiện có. Giao diện và biển có chữ Anh–Việt.

Host kiểm tra người đang dùng bảng, khu hợp lệ, trạng thái ca và thời gian hồi. Mỗi sự kiện mang mã ca và thời hạn. Các máy dựng giao diện và âm báo theo sự kiện. Dùng đường xác thực theo ca trong `Net` và chuyển cảnh hiện có để tín hiệu cùng mạch đèn được dọn khi đổi màn. Thử mức tăng lưu lượng trung bình dưới **2 KB/s mỗi client** cho riêng bảng và tín hiệu trong một phút thao tác. [Xác thực thao tác theo ca trong Net](../core/net.gd)

### Waterfall cho bản 0.10.0

| Thứ tự | Ước lượng | Đầu ra |
| --- | --- | --- |
| 1. Chốt thiết kế | 1–2 ngày công | Ghi tên khu trên cả ba màn, chọn chỗ đặt bảng và đèn, chốt thời lượng tín hiệu và phương án solo. |
| 2. Làm logic và đồng bộ | 2–3 ngày công | Bảng và công tắc có quyền thao tác rõ ràng, tín hiệu có giới hạn tần suất, mạch đèn đặt lại khi đổi ca hoặc rời trận. |
| 3. Tích hợp giao diện và asset | 2–3 ngày công | Ba nút tín hiệu, nhãn khu, trạng thái đèn, biển chỉ dẫn và hai ngôn ngữ. |
| 4. Ghi dữ liệu chơi thử | 1 ngày công | Log cục bộ theo mã ca cho lần bật đèn, tín hiệu, món đầu tiên về xe, thời gian trực xe và số người bỏ lại. |
| 5. Kiểm thử cuối đợt và sửa lỗi | 2–3 ngày công | Chạy solo, ENet, Radmin và đóng gói bản Windows sau khi sửa các lỗi tìm thấy. |

Tổng **8–12 ngày công cho một người**. Ước lượng gồm các lượt kiểm thử cuối đợt và giả định có người tham gia Radmin trong khung đó.

### Nghiệm thu bản 0.10.0

- Chạy trọn hợp đồng solo và co-op. Thử tối thiểu một nhóm hai người và một nhóm ba hoặc bốn người qua Radmin trên nhiều máy. Hai đội đều có ít nhất một lần tín hiệu dẫn tới hành động quan sát được trong trận, ví dụ đổi tuyến, tới hỗ trợ hoặc quay về xe.
- Trong buổi thử cuối đợt, so một lượt dùng Discord với một lượt dùng Discord cùng bảng ca, trên cùng địa điểm và điều kiện. Ghi hành động sau từng tín hiệu và thời gian người chơi đứng ở xe. Nếu vai trực thường xuyên chờ lâu, giảm thao tác bắt buộc và dời điểm điều phối gần luồng giao hàng.
- Kiểm tín hiệu khi tắt âm thanh, chữ Anh–Việt, hai người gửi cùng lúc, client rời khi đèn đang bật và yêu cầu cũ tới sau khi đổi màn. Hai máy phải thấy cùng trạng thái đèn. Bảng ca phải dùng được từ vị trí cho phép với phím điều khiển hiện có.
- Sau tối đa hai lần gặp mỗi quái công nghiệp, người mới mô tả được dấu hiệu báo nguy hiểm và nêu được một cách đối phó. Chạy lại đường mang đồ cồng kềnh và xác nhận lối vòng về xe ở ca 2, ca 3 luôn đi được trong mọi trạng thái đèn và cửa chuyển hàng.

## Bản 0.11 với phiếu việc phụ theo ca

Sau khi đội đã chơi thử bảng điều phối, thêm **một phiếu việc phụ mỗi ca**. Văn phòng yêu cầu đưa một món cồng kềnh qua đường Xe đẩy kiểm kê trong lúc cảm biến được reset. Kho yêu cầu thu hồi một kiện đã bị Hàm Cân kéo về ô hàng giữ rồi đưa lên xe. Xưởng yêu cầu chuyển một thùng vải qua cửa trống. Phiếu hoàn thành cộng một khoản nhỏ vào quỹ vật tư. Đội có thể rút theo luật hợp đồng hiện tại, kể cả khi phiếu chưa xong. Mỗi phiếu được tính thưởng đúng một lần, dựa trên món hoặc sự kiện do host xác nhận.

Ước lượng **6–9 ngày công** để làm phiếu, dấu nhận diện hàng, dòng kết quả ca và kiểm thử solo/co-op. Đạt khi đội có lý do để chọn nhận hoặc bỏ phiếu trong ít nhất hai tình huống, và log xác nhận thưởng không tính trùng qua đổi ca. Chốt tiếp việc tăng biến thể hoặc xây màn mới dựa trên chỗ người chơi lặp tuyến nhiều nhất.

## Màn tiếp theo sau buổi chơi thử

Ứng viên là **Trạm bơm bỏ hoang**, một tầng, với lối thấp ngắn và sàn bảo trì cao dài hơn. Nước dâng theo chu kỳ, làm thay đổi lựa chọn khi vận chuyển. Một sinh vật có chân bẹt hiện trên tuyến thấp, bám đường ống khi nước xuống rồi bò ra khi nước dâng. Lối cao đưa được cả đồ cồng kềnh về xe. Nếu triển khai, bắt đầu với một bố cục và một quái để đo lựa chọn tuyến trong một ca. Dự trù sơ bộ **10–16 ngày công** khi hình khối, tín hiệu nước và đường vận chuyển đã chốt.

### Bản chơi thử 0.12.0

Trạm bơm là lựa chọn cho ca 3, cạnh Xưởng may. Mỗi chu kỳ có 18 giây nước thấp, 6 giây dâng, 16 giây ngập và 6 giây rút. Bọ Ẩm Ống bò khỏi ống khi nước dâng, săn trong bể lúc ngập và lui về ống khi nước rút. Phiếu phụ dùng cụm van cồng kềnh để thử luồng vận chuyển qua sàn bảo trì.

Buổi chơi thử kế tiếp cho cùng đội mang một món qua lối thấp và một món qua sàn bảo trì. Ghi thời gian từ bàn giao đến xe, số lượt đổi đường sau cảnh báo nước dâng và số người nhận ra sinh vật trước lần bị đuổi đầu tiên. Dùng kết quả để cân lại thời lượng nước thấp, khoảng đọc bảng và vị trí đặt hàng của ca.

### Bản chơi thử 0.13.0

Chế độ Diễn tập một ca mở trực tiếp bốn địa điểm, hỗ trợ solo và co-op. Lượt thử lại dùng cùng seed bố cục và đồ nhặt. Mỗi lượt cấp một nêm cửa và một đèn công tác.

Kết quả Trạm bơm hiện số lượt bê hàng từ đầu bắc ra đầu nam theo tuyến. Thời gian giao tính từ lúc món hàng đi hết tuyến tới lúc lên xe. Đổi tuyến được ghi khi đội quay lại đầu bắc lối thấp lúc nước dâng hoặc đang ngập rồi bê đúng món đó qua sàn bảo trì. Host lưu một báo cáo JSON trong thư mục `user://pump-playtest` sau mỗi ca Trạm bơm có kết quả. Báo cáo dùng số liệu tổng hợp và seed màn.

### Bản chơi thử 0.14.0

Ở đầu bắc lối thấp có một tủ bơm dự phòng. Bấm E khi nước thấp để kéo dài pha đó thêm 8 giây. Mỗi ca có một lượt kích hoạt dùng chung. Host xác nhận người đang ở gần bảng và đồng bộ thời gian mới tới cả đội. Khi hết khoảng gia hạn, nước dâng và Bọ Ẩm Ống ra khỏi ống theo chu kỳ.

Màn kết quả và báo cáo JSON ghi đã dùng bơm hay chưa và số lượt bê hàng đi hết lối thấp trong phần thời gian kéo dài. Có thể chơi lại cùng bố cục để so sánh một lượt giữ bơm cho cuối pha và một lượt dùng ngay khi bắt đầu pha nước thấp.

### Bản chơi thử 0.15.0

Nhân viên thu dọn mặc đồ bảo hộ với mặt nạ hai phin lọc, mũ có khóa kính, radio và túi dụng cụ. Khi bắt đầu phòng co-op, mỗi người nhận một màu và số áo từ 01 đến 04. Số áo ở ngực và lưng đi theo người qua các ca, kể cả khi một đồng đội rời trận. Người chơi solo dùng số 01.

### Bản chơi thử 0.16.0

Búa cộng hưởng giá $40, dùng quỹ chung và giao cạnh xe vào ca sau. Mỗi lượt diễn tập cấp một búa. Búa dùng chung vị trí cầm với hàng. Ba cú trúng hạ ma-nơ-canh, Áo Lộn Mặt hoặc Bọ Ẩm Ống khi đã ra khỏi ống. Hàm Cân chịu bốn cú và nhả kiện đang giữ khi bị hạ. Quái đã gục giữ nguyên trạng thái đến cuối ca. Xe đẩy kiểm kê vẫn dùng bảng reset.

Giới thiệu của Zeekerss đặt việc mua dụng cụ bên cạnh mục tiêu thu gom đủ chỉ tiêu và phối hợp. Night Shift dùng búa như một lựa chọn trong quầy vật tư giữa ca, để đội tự phân người cầm búa và người bê hàng. [Lethal Company trên Steam](https://store.steampowered.com/app/1966720/Lethal_Company/)

## Waterfall sau bản 0.16.0

Hợp đồng ba ca, bốn địa điểm, Diễn tập, bảng điều phối, quầy vật tư và Búa cộng hưởng là nền cho đợt này. Lethal Company dùng chỉ tiêu thu gom, dụng cụ mua bằng tiền trong game, thông tin từ xe và chuyến đi có mức rủi ro khác nhau để tạo lựa chọn cho cả đội. Night Shift áp dụng các nguyên tắc đó vào đội thu dọn và xe công tác. [Giới thiệu chính thức của Zeekerss](https://store.steampowered.com/app/1966720/Lethal_Company/)

Thứ tự bàn giao là **trang bị → thông tin → lựa chọn địa điểm → màn mới → tiến trình → kiểm thử phát hành**. Chốt phạm vi, danh sách asset, luật solo/co-op và đầu ra trước khi viết code. Tích hợp theo thứ tự này rồi thực hiện buổi chơi thử và cân bằng toàn bộ ở phase cuối. Mốc bên dưới là ước lượng ngày công cho một người, với asset gốc dựng trong Godot và thời gian hẹn người chơi Radmin tính riêng.

| Phase | Ước lượng | Đầu ra |
| --- | --- | --- |
| **1 · 0.17.0 — Trang bị và giao nhận** | 6–8 ngày | Danh mục vật tư có giá, lượng đặt và trạng thái giao. Quỹ chung thanh toán cuối ca. Hàng giao cạnh xe vào ca sau. Thêm **đèn pin tầm xa** với chùm sáng hẹp và pin giới hạn, cùng **cọc phản quang** đặt ở chỗ rẽ. Cho thử trang bị trong Diễn tập. |
| **2 · 0.18.0 — Điều phối và khảo sát** | 6–9 ngày | Nâng cấp bảng ca thành sơ đồ khu đã khảo sát. Hiện số áo đồng đội, vị trí báo gần nhất kèm thời điểm và điểm cần bàn giao. Người trong màn gửi vị trí bằng trạm khảo sát. Solo xem hướng về lối ra tại các trạm đã dùng. |
| **3 · 0.20.0 — Chọn địa điểm và mức rủi ro** | 7–10 ngày | Sau ca Kho, đội chọn Xưởng may hoặc Trạm bơm dựa trên điều kiện, giá trị hàng và nguy cơ ghi trên phiếu ca. Mỗi nơi có một biến thể do host chọn theo seed. Xưởng đổi cặp cửa chuyển hàng. Trạm bơm đổi nhịp nước hoặc vị trí cụm van trong phạm vi đã định. |
| **4 · 0.19.0 — Trạm phân loại phế liệu** (làm trước phase 3) | 10–15 ngày | Một màn công nghiệp có đường băng chuyền ngắn, nền kim loại ồn và hành lang kiểm định xa hơn. Quái nguyên bản **Kẻ Nghe Sàn** lần theo tiếng chạy hoặc tiếp đất trên sàn kim loại. Đội có thể đi chậm, vòng qua hành lang hoặc phối hợp dùng búa. Thêm một phiếu đưa kiện máy ép về xe qua hành lang kiểm định. |
| **5 · 0.21.0 — Hồ sơ ca và tiến trình** | 5–8 ngày | Sổ tay ghi địa điểm đã khảo sát, quái đã gặp, cách nhận biết pha nguy hiểm và các hợp đồng đã hoàn thành. Mở phiếu hợp đồng khó hơn và dấu hiệu nhận diện bằng thành tích. Tích hợp hướng dẫn thao tác vào Diễn tập và lưu hồ sơ trên máy. |
| **6 · 0.22.0 — Kiểm thử và đóng gói** | 5–8 ngày | Chạy trọn hợp đồng solo và co-op trên Windows. Chơi qua Radmin với nhóm 2 người và nhóm 3–4 người. Cân chỉ tiêu, giá vật tư, tuyến rút và khoảng cảnh báo. Xuất ZIP có hướng dẫn Anh–Việt và giấy phép. |

Tổng ước lượng **39–58 ngày công**, khoảng **8–12 tuần** với một người làm 5 ngày mỗi tuần.

### Chi tiết bàn giao và nghiệm thu

1. **Trang bị.** Búa và hàng dùng chung ô cầm tay. Đèn pin tầm xa thay đèn đang đeo khi được trang bị. Cọc được mang tới nơi cần đánh dấu rồi đặt xuống. Đèn tầm xa dùng soi đường và giữ ma-nơ-canh dưới ánh sáng từ xa. Cọc giúp đánh dấu chỗ rẽ hoặc điểm tập kết hàng. Làm model đèn, cọc và thùng giao dụng cụ. Nghiệm thu giao đúng ca, hai người mua cùng lúc chỉ trừ quỹ theo đơn hợp lệ, và mỗi món có một người giữ tại một thời điểm.
2. **Điều phối.** Dùng bốn màn có sẵn và tên khu đã tồn tại. Làm một mặt bảng mới, biểu tượng số áo, dấu vị trí cũ và trạm khảo sát dùng lại được. Nghiệm thu bằng hai tình huống thực tế. Ở Xưởng, người dùng bảng gọi đúng khu có hàng rồi quay lại hỗ trợ. Ở Trạm bơm, đội nhận tín hiệu và chủ động đổi sang sàn bảo trì khi nước dâng. Tín hiệu có chữ đọc được khi tắt âm thanh. Bảng dọn thông tin khi sang ca.
3. **Địa điểm và rủi ro.** Hiện rủi ro cụ thể trước lúc chốt, ví dụ nhịp nước thấp ngắn hơn với cơ hội thu thêm hàng ở kho sâu. Mọi biến thể có một lối rút cho kiện lớn. Dùng fingerprint bố cục hiện có và ghi tên biến thể trên phiếu để tái hiện. Nghiệm thu trên 20 seed cho mỗi nơi với kiểm tra đường đi, vị trí kiện vượt được cửa và kết quả thống nhất giữa các máy.
4. **Màn và quái mới.** Giới hạn màn đầu ở một tầng và khoảng 8–10 khu. Làm một bộ băng tải, máy ép, lưới chắn, vạch sàn và biển khu, ba món nhỏ, một kiện lớn và một bộ rig quái. Quái lộ hình, quay đầu về phía tiếng động rồi mới truy đuổi. Dải sàn và tư thế quay đầu báo nguy hiểm khi tắt tiếng. Chốt số đòn hạ quái từ ba trở lên. Nghiệm thu sau tối đa hai lần chạm trán, người mới giải thích được quy luật và mang được kiện lớn về xe bằng một tuyến khác.
5. **Tiến trình.** Hồ sơ cá nhân lưu cục bộ, có phiên bản dữ liệu. Host sở hữu điều kiện và kết quả của hợp đồng đang chơi. Mở khóa bằng việc đã làm hoặc đã quan sát, nên phần thưởng đầu tập trung vào nội dung và nhận diện. Nghiệm thu bằng ba trường hợp mở game lần đầu, đọc hồ sơ cũ và khôi phục hồ sơ hỏng. Kiểm phần thưởng ghi một lần khi thoát ca hoặc mở lại kết quả.
6. **Phát hành.** Dùng một seed lặp lại ở Trạm bơm để so hai lượt có và thiếu hỗ trợ điều phối. Ghi thời gian đưa món đầu lên xe, số lần tín hiệu khiến đội đổi tuyến, thời gian đứng ở xe, số đòn trúng, số món giao và số người bỏ lại. Chạy thêm các trường hợp tranh nhặt, rời phòng khi cầm đồ, yêu cầu từ ca trước tới muộn, người tải chậm, đóng cửa lúc có hàng và kết thúc khi thiếu người. Nghiệm thu khi quỹ, quyền giữ đồ, lượng hàng, số đòn và kết quả khớp trên các máy.

### 0.17.0 — Trang bị và giao nhận

| Vật tư | Đơn giá thử | Tối đa mỗi lượt giao | Cách dùng |
| --- | ---: | ---: | --- |
| Chèn cửa | $20 | 1 | Dùng Q vào cửa đang mở, trừ lượng chung. |
| Đèn công trường | $30 | 1 | Dùng R trên nền, trừ lượng chung. |
| Búa cộng hưởng | $40 | 1 | Nhặt bằng E. Cầm búa và nhấp chuột trái để đánh. |
| Đèn pin tầm xa | $35 | 1 | Nhặt bằng E rồi nhấp chuột trái để trang bị. F bật/tắt chùm 32 m, góc 14°. Pin tính 60 giây chiếu sáng, sau đó trở về đèn mặc định. |
| Cọc phản quang | $10 | 2 | Nhặt bằng E rồi nhấp chuột trái trên nền để đánh dấu đến cuối ca. |

Quầy vật tư hiện đơn giá, số lượng đã đặt và ca giao ở màn kết quả. Host kiểm tra quỹ, giới hạn và số lượng lúc gửi đơn để hai yêu cầu cùng đặt một đơn vị chỉ tính tiền một lần. Ca tiếp theo có thùng giao cạnh xe, chèn cửa và đèn công trường vào lượng chung, ba dụng cụ cầm tay xuất hiện cạnh thùng. Diễn tập cấp một món mỗi loại.

Đã qua smoke test solo, Diễn tập và ENet trên cùng máy. ENet kiểm tra cả tranh đặt cọc, giao hai cọc ở ca sau và đồng bộ đèn pin đã trang bị cùng cọc đã đặt. Đã kiểm bố cục quầy ở 1280×720 bằng cả hai ngôn ngữ và khởi động bản Windows từ `build/0.17.0`.

Các mức giá, số lượng và pin là thông số thử. Cần một lượt Radmin với hai đội dùng cùng mức quỹ. Một đội ưu tiên phòng vệ, đội kia ưu tiên đánh dấu tuyến và đưa kiện về xe. Ghi món đã mua, thời gian đưa kiện đầu tiên về xe và những chỗ đội thực sự dùng cọc hoặc đèn tầm xa.

### 0.18.0 — Điều phối và khảo sát (bước đầu)

Mỗi màn có ba **trạm khảo sát** gắn tường ở phía tây, phía trong và phía đông. Vị trí được chọn tự động từ bố cục: ô sâu nhất trong từng dải cột, có tường phía sau, ô phía trước trống, cách cửa và đồ trang trí. Văn phòng đổi bố cục theo ca nên trạm cũng có thể dời theo. Bấm E vào trạm để báo vị trí. Host kiểm tra khoảng cách, người còn sống và giới hạn 1 lần mỗi 3 giây mỗi người, rồi phát cho cả đội kèm mã ca. HUD hiện dòng chữ màu xanh, kèm âm báo ngắn, nên vẫn đọc được khi tắt âm thanh.

Cạnh bảng điều phối trên xe có **sơ đồ khảo sát**. Sơ đồ vẽ tường của màn, theo hướng người chơi đi từ xe vào (càng sâu càng lên trên). Trên sơ đồ có các trạm, sáng xanh khi đã khảo sát, số áo từng người đặt tại trạm báo gần nhất, và dấu ◆ ở điểm bàn giao. Bên phải là danh sách số áo, trạm và số giây từ lần báo. Chơi một mình thì trạm đã dùng vẽ mũi tên LỐI RA trên sàn theo đường ngắn nhất ra xe. Sơ đồ được dọn khi sang ca.

Chưa làm trong bước này: ghi số lần báo vị trí vào log chơi thử, chọn trạm bằng tay cho từng màn, và nghiệm thu hai tình huống Xưởng/Trạm bơm qua Radmin.

### 0.20.0 — Chọn địa điểm và mức rủi ro (bước đầu)

Sau ca Kho, màn kết quả hiện **phiếu ca cuối** với ba thẻ (Xưởng may, Trạm bơm, Trạm phế liệu). Khi ca 2 được chốt, host tung trước một seed cho mỗi địa điểm, nên mỗi thẻ nêu được biến thể sẽ gặp, mức rủi ro, số món nhỏ và kiện lớn đếm từ đúng bố cục, và câu mô tả lời/lỗ. Chỉ host bấm chọn; client thấy cùng phiếu, thẻ bị khóa. Lựa chọn ở menu là chọn sẵn. Ca cuối tải đúng seed trên thẻ, và HUD đầu ca ghi "Điều kiện: …" để tái hiện.

| Địa điểm | Biến thể 0 | Biến thể 1 |
| --- | --- | --- |
| Xưởng may | Cửa chuyển hàng ở giữa (rủi ro vừa) | Cửa chuyển sát hai bên phòng (rủi ro vừa, đổi tuyến) |
| Trạm bơm | Nhịp nước thường 18/6/16/6 giây (vừa) | Nước thấp 12 giây, ngập 22 giây, thêm 3 món ở phòng sâu phía bắc (cao) |
| Trạm phế liệu | Kẻ Nghe Sàn ngủ như thường (vừa) | Thức sau 40% thời gian thường, thêm 3 món trên sàn thép (cao) |

Biến thể đi qua danh sách mô-đun của `_begin_game`, nên đổi hàng bố cục và mã kiểm tra; sai thì vẫn báo `ERR_LAYOUT_MISMATCH`. Kiểm tra: 100 seed mỗi địa điểm cho ra biến thể hợp lệ có mã khác nhau; cả hai biến thể của từng màn có đường từ xe tới mọi món, tuyến bê kiện lớn khi cửa tắt đóng, và trạm khảo sát đến được. Test mạng kiểm tra client không chọn được và mọi máy tải cùng seed, cùng biến thể.

Chưa làm trong bước này: biến thể thứ ba, đổi vị trí cụm van, cho cả đội bỏ phiếu thay vì host chốt, và buổi chơi thử Radmin để cân lời/lỗ của từng biến thể.

### 0.21.0 — Hồ sơ ca và tiến trình (bước đầu)

Menu có nút **Sổ tay**. Sổ lưu trên từng máy (`user://profile.json`, có số phiên bản dữ liệu) và ghi lại:

- số ca đã làm và số lần báo trạm khảo sát ở từng địa điểm (Diễn tập không tính ca);
- quái đã thấy: quái lọt vào khung camera trong 14 m, không bị tường/cửa che. Mỗi loại tính một lần mỗi ca. Mục đã mở hiện tên và cách nhận biết lúc nó nguy hiểm; mục chưa mở hiện "???";
- số hợp đồng ba ca đã hoàn thành (đủ chỉ tiêu), tính riêng hợp đồng khó. Mỗi hợp đồng chỉ ghi một lần dù kết quả được mở lại.

Hoàn thành một hợp đồng mở ô **Hợp đồng khó** ở menu. Chỉ host chọn ô này, và phòng chờ của mọi người đều thấy. Hợp đồng khó có chỉ tiêu ×1,25 (làm tròn lên bậc 10) và quỹ khởi đầu $10 thay vì $30. HUD ghi "Hợp đồng khó".

Thành tích mở **dấu tay áo**: một băng màu trên hai tay áo công nhân, và tên dấu hiện trong phòng chờ.

| Dấu | Điều kiện |
| --- | --- |
| Thợ hợp đồng | Hoàn thành một hợp đồng |
| Khảo sát viên | Báo trạm 10 lần |
| Người ghi chép | Thấy đủ 6 loại quái |
| Đi khắp nơi | Làm ca ở đủ 5 địa điểm |
| Mũ cứng | Hoàn thành một hợp đồng khó |

File sổ hỏng hoặc của bản mới hơn sẽ được giữ lại thành `profile.json.broken-<thời gian>`, sổ mới được tạo, và Sổ tay báo cho người chơi biết.

Chưa làm trong bước này: hướng dẫn thao tác trong Diễn tập, mở thêm nội dung bằng thành tích, và buổi chơi thử để cân hợp đồng khó.

### 0.22.0 — Trạm biến áp bỏ hoang (màn thứ sáu, bước đầu)

Màn ca cuối thứ tư, dựng theo cùng nguyên tắc đã rút ra từ Lethal Company: một luật đọc được bằng mắt và một lựa chọn tuyến rõ. Luật của màn là **ánh sáng**: quái bị đèn pin thu hút, nên đội phải chọn giữa thấy đường và bị thấy.

| Khu | Vai trò |
| --- | --- |
| Phòng điều khiển (sảnh, phía nam) | Điểm bàn giao, cạnh cửa chính. |
| Sảnh máy biến áp (giữa) | Ba máy biến áp dầu chắn giữa sảnh. Đèn trần sáng, là lối ngắn lên phía bắc. Thiêu Thân lượn quanh các đèn này. |
| Hành lang cáp (phía tây) | Lối dài, không đèn, phải bật đèn pin. Tường chắn ánh đèn khỏi sảnh. |
| Phòng ắc quy (tây bắc) và phòng tủ điện (đông bắc) | Nhiều hàng nhỏ và hai giàn tụ điện. Phòng tủ điện mở thẳng ra góc đông bắc sảnh. |
| Phòng rơ-le (đông nam) | Phòng phụ, vào qua cửa từ sảnh hoặc phòng điều khiển. |

**Thiêu Thân** ngủ bám trần sảnh `GameConfig.MOTH_WAKE_DELAY_SEC` giây đầu ca, rồi lượn lần lượt qua sáu đèn sảnh. Khi thấy đèn pin đang bật trong `MOTH_NOTICE_RANGE` m và không bị tường/cửa che, nó quay về phía đèn, đốm cánh sáng cam và vo ve trong `MOTH_TELL_SEC` giây (một mình lâu hơn). Tắt đèn pin trong lúc đó thì nó mất dấu. Hết thời gian cảnh báo, nó lao tới, bám theo đèn khi đèn còn bật, hoặc lao tới chỗ đèn vừa tắt rồi lục tìm. Chạm vào người là chết. **Đèn công trường** đặt trong `MOTH_LURE_RANGE` m kéo nó ra khỏi mọi đèn pin cho tới khi đèn hết. Búa cần `MOTH_HITS` cú. Đèn trần gần nó chập chờn, nên đọc được vị trí của nó khi tắt tiếng.

Hàng: cầu chì sứ, đồng hồ đo điện, chuỗi sứ cách điện. Kiện lớn: giàn tụ điện. Phiếu việc phụ: bê giàn tụ điện có dấu theo hành lang cáp từ bắc xuống nam.

| Biến thể | Nội dung | Rủi ro |
| --- | --- | --- |
| 0 · Đèn sảnh còn sáng | Bố cục gốc. Đi qua sảnh với đèn pin tắt. | Vừa |
| 1 · Sảnh mất điện | Sáu đèn sảnh tắt, có thêm ba món trong sảnh. Phải bật đèn pin trong sảnh. | Cao |

Quái mới vào nhóm `Profile.THREAT_GROUP` và có mục riêng trong Sổ tay, nên dấu "Người ghi chép" giờ cần thấy đủ 7 loại quái, và dấu "Đi khắp nơi" cần làm ca ở đủ 6 địa điểm.

Kiểm tra: test bố cục chạy cả hai biến thể (đường từ xe tới mọi món, tuyến bê kiện lớn khi cửa đóng, ba trạm khảo sát đến được). Test chơi một mình `--substation` kiểm tra quái ngủ đầu ca, bỏ qua người tắt đèn, tường che đèn, cảnh báo trước khi lao, tắt đèn thì mất dấu, đèn công trường kéo quái đi, và người giữ đèn bị bắt.

Chưa làm trong bước này: model quái tải về (hiện dựng bằng khối), âm thanh thu sẵn cho quái, cầu dao bật/tắt đèn sảnh trong ca, và buổi chơi thử Radmin trên màn mới. Phase kiểm thử và đóng gói dời sang 0.23.0.

### 0.23.2 — Thịt treo ở Kho lạnh

Thay các xác treo dựng bằng khối bằng model "Pig Carcass" (oparaskos, CC BY 4.0): nửa con bổ dọc kèm móc, nhuộm đỏ sẫm để giống thịt bò tảng. Móc của model gắn thẳng vào ray. Chỉ là đồ trang trí, không có va chạm; luật chơi không đổi.

### 0.23.1 — Model kinh dị cho Kẻ Treo Móc và Thiêu Thân

Thay hai con quái dựng bằng khối (trông hoạt hình) bằng model Sketchfab CC BY 4.0, ghi trong CREDITS.md:

- **Kẻ Treo Móc**: "Creeping Shadow Creature" (Purple.Point), có khung xương. Treo ngược bằng cổ chân vào móc, tay buông xuống rồi vươn ra khi thấy người, đầu ngẩng lên, mắt sáng. Dáng tính bằng code mỗi frame (`hanger_body.gd`), không dùng animation của model. Lưu ý: lưới của model do AI tạo (Tripo).
- **Thiêu Thân**: bản quét bướm đầu lâu thật (The Watt Institution). Bản quét gập cánh, nên lúc tải được cắt một lần thành thân và hai cánh có khớp ở vai: cánh xòe về phía trước khi bay, vỗ lên xuống, lật ngửa khi bám trần (`moth_body.gd`).

Luật chơi và mạng không đổi.

### 0.23.0 — Kho lạnh bỏ hoang (màn thứ bảy, bước đầu)

Màn ca cuối thứ năm. Luật của màn là **tư thế**: quái chỉ thấy người đứng thẳng gần ray móc trên trần, nên đội phải chọn giữa đi nhanh mà bị thấy và cúi xuống đi chậm.

| Khu | Vai trò |
| --- | --- |
| Bến bốc hàng (phía nam) | Điểm bàn giao, cạnh cửa chính. |
| Sảnh treo hàng (giữa) | Ray móc hình chữ 日 trên trần, xác đông lạnh treo dọc ray, vạch vàng dưới sàn đánh dấu ray. Ba chồng thùng hàng cao 1,9 m che được người đứng. Lối ngắn lên phía bắc. |
| Hành lang đóng gói (phía đông) | Lối dài, không ray, nối bến bốc hàng với phòng máy. Có cửa sang sảnh. |
| Hai phòng cấp đông (tây bắc, bắc) và phòng máy nén (đông bắc) | Nhiều hàng nhỏ và hai cụm máy nén. Ba phòng nối với nhau bằng cửa, nên đi được từ hành lang sang cả ba mà không qua sảnh. |

**Kẻ Treo Móc** treo ngược trên ray, ngủ `GameConfig.HANGER_WAKE_DELAY_SEC` giây đầu ca, rồi đi tuần theo ray. Nó thấy người **đứng thẳng** (không ngồi), cách nó tới `HANGER_NOTICE_RANGE` m, cách ray tới `HANGER_RAIL_REACH` m, không bị tường/cửa/chồng thùng che. Khi thấy, móc lách cách, hai tay giơ lên trong `HANGER_TELL_SEC` giây (một mình lâu hơn); ngồi xuống lúc đó thì nó mất dấu. Hết thời gian cảnh báo, nó lao theo ray tới điểm gần người nhất và bắt người đứng trong 1,25 m. Nó không rời ray được. Búa cần `HANGER_HITS` cú. Đèn gần nó chập chờn khi nó thức.

Hàng: cá ngừ đông lạnh, van amoniac, máy ghi nhiệt độ. Kiện lớn: cụm máy nén. Phiếu việc phụ: bê cụm máy nén có dấu theo hành lang đóng gói từ bắc xuống nam.

| Biến thể | Nội dung | Rủi ro |
| --- | --- | --- |
| 0 · Ray chỉ trong sảnh | Bố cục gốc. Hành lang đóng gói an toàn. | Vừa |
| 1 · Ray kéo dài | Cửa sảnh–hành lang thành lối mở, ray chạy tiếp suốt hành lang, có thêm ba món. | Cao |

Phiếu ca cuối giờ có năm thẻ và vẫn vừa màn hình 720p. Dấu "Người ghi chép" cần thấy đủ 8 loại quái, "Đi khắp nơi" cần đủ 7 địa điểm.

Kiểm tra: test bố cục chạy cả hai biến thể. Test chơi một mình `--cold` kiểm tra quái ngủ đầu ca, bỏ qua người ngồi, chồng thùng che người đứng, hành lang ngoài ray, cảnh báo trước khi lao, ngồi xuống thì mất dấu, và người đứng bị bắt.

Chưa làm trong bước này: model quái tải về (hiện dựng bằng khối), âm thanh thu sẵn, và buổi chơi thử Radmin. Phase kiểm thử và đóng gói dời sang 0.24.0.

### 0.19.0 — Trạm phân loại phế liệu (bước đầu)

Phase 4 làm trước phase 3 theo yêu cầu, nên phase 3 dời sang 0.20.0. Nghiên cứu cách Lethal Company dựng map và thiết kế chi tiết nằm ở [SCRAP_YARD_PLAN.md](SCRAP_YARD_PLAN.md).

Menu cho chọn màn ca cuối: Xưởng may, Trạm bơm hoặc Trạm phân loại phế liệu (`ShiftSites.FINAL_SITES`). Diễn tập mở thẳng được màn mới. Màn có băng chuyền cao 1,15 m chia đôi tòa nhà, chỉ qua được ở khe thép giữa (ngắn, ồn) và khe cao su sát tường tây (xa, êm). Sàn thép viền vàng phủ sảnh giữa và phòng máy ép. Hành lang kiểm định lát cao su chạy dọc tường đông. Lối thoát hiểm ở góc tây nam. Đồ nhỏ: cụm bánh răng, bo mạch điều khiển, cuộn dây đồng. Đồ cồng kềnh: kiện máy ép.

**Kẻ Nghe Sàn** ngủ ở hố bảo trì `GameConfig.LISTENER_WAKE_DELAY_SEC` giây đầu ca. Host lấy mẫu vị trí người chơi đã đồng bộ theo cửa sổ 0,25 giây. Chạy nhanh hơn `LISTENER_RUN_SPEED` hoặc tiếp đất trên sàn thép là có tiếng; bước dịch chuyển (lên/xuống xe) bị bỏ qua. Nó quay đầu 1,1 giây (một mình 1,6 giây), mắt đỏ và rít, rồi lao theo navmesh tới **chỗ phát tiếng**, không bám theo người. Lục tìm 3,5 giây rồi bò về hố. Đụng sát nó khi đang nghe cũng tính là tiếng. Búa cần `LISTENER_HITS` cú. Phiếu việc phụ: bê kiện máy ép có dấu qua hành lang kiểm định từ bắc xuống nam.

Chưa làm trong bước này: âm thanh thu sẵn riêng cho quái, ảnh chụp kiểm tra hình ảnh và buổi chơi thử Radmin trên màn mới.
