# Trạm phân loại phế liệu — nghiên cứu map và thiết kế (0.19.0)

Tài liệu này bổ sung [nghiên cứu Lethal Company](LETHAL_COMPANY_DESIGN_RESEARCH.md) ở phần **thiết kế map**, rồi áp dụng cho màn thứ năm của Night Shift. Night Shift không chép bố cục, tên, hình hay quái của Lethal Company. Chỉ học nguyên tắc rồi dựng lại bằng hình khối và quái nguyên bản.

## 1. Lethal Company dựng map thế nào

| Nguyên tắc | Ở Lethal Company | Nguồn |
| --- | --- | --- |
| Hai lớp rủi ro | Mỗi điểm đến có quãng đường ngoài trời từ tàu tới cửa chính, cộng nội thất ghép mô-đun. Thời tiết làm quãng ngoài trời khó hơn. | [Hướng dẫn các moon](https://www.gameskinny.com/tips/lethal-company-all-moons-guide-planet-monsters-fire-exits-and-hazards/) · [Danh sách moon theo độ khó](https://www.gamerevolution.com/guides/958814-lethal-company-planets-list-moons-difficulty-levels) |
| Lối thoát phụ | Ngoài cửa chính còn một hoặc nhiều lối thoát hiểm. Lối thoát hiểm thường ở xa tàu hoặc khó tới (lên cầu thang, theo ống, cần thang), nhưng mở ra phần sâu của nội thất. | [Vị trí lối thoát hiểm](https://www.destructoid.com/?p=496539) · [Hướng dẫn các moon](https://www.gameskinny.com/tips/lethal-company-all-moons-guide-planet-monsters-fire-exits-and-hazards/) |
| Nội thất có tính cách | Nhà máy: kim loại, đèn huỳnh quang mờ, ống hơi, mê cung phân nhánh từ cửa chính. Biệt thự: phòng rộng, ít ngõ cụt nên quái dễ tới gần. Hầm mỏ: hai phần (mỏ và hang), có hố sâu. | [Hướng dẫn bố cục nội thất](https://dungeonpath.com/posts/lethal-company/interior-layouts-guide/) · [Bố cục nhà máy](https://www.switchbladegaming.com/co-op-games/lethal-company-facility-layouts/) · [Hướng dẫn Mineshaft](https://dotesports.com/indies/news/lethal-company-mineshaft-guide-location-entities-scrap-and-more) |
| Món giá trị đổi trạng thái màn | Gỡ thiết bị nguồn ở phòng sâu nhất làm mất điện cả tòa nhà: một món đắt đổi lấy bóng tối cho cả đội. | [Có nên gỡ Apparatus](https://dotesports.com/indies/guides/should-you-remove-the-apparatus-in-lethal-company-answered) |
| Cấp rủi ro công khai | Mỗi điểm đến có nhãn rủi ro, phí và số đồ. Đội chọn nơi theo lời và lỗ. | [Nhãn rủi ro](https://www.destructoid.com/what-do-hazard-levels-mean-in-lethal-company/) |

**Rút ra cho Night Shift**

1. Mỗi màn công nghiệp nên có **một lựa chọn tuyến** rõ: đường ngắn nhưng ồn hoặc nguy hiểm, đường dài nhưng an toàn. Kho có làn kiểm hàng và lối vòng. Trạm bơm có lối thấp và sàn bảo trì. Màn mới làm điều này bằng **âm thanh của sàn**.
2. Thêm **lối thoát hiểm**: cửa ở góc xa của tòa nhà, gần các phòng sâu. Lối này giúp rút nhanh từ trong ra, nhưng ra ngoài thì phải đi bộ xa hơn qua bãi để về xe.
3. Màn có **tính cách riêng** nhờ một luật đọc được bằng mắt: sàn thép có vạch vàng là sàn ồn, thảm cao su là sàn êm.
4. Quái phải **lộ dấu hiệu trước khi tấn công**: quay đầu về phía tiếng động, mắt sáng lên, rồi mới lao tới.

## 2. Màn: Trạm phân loại phế liệu

Một tầng, khung 33 × 21 ô như các màn công nghiệp khác. Xe, bãi và cửa chính đặt ở cùng chỗ.

| Khu | Vai trò |
| --- | --- |
| Sảnh nhận hàng (giữa, phía nam) | Điểm bàn giao, gần cửa chính. |
| Băng chuyền chính (giữa tòa nhà, chạy đông–tây) | Thân băng cao 1,1 m, không trèo qua được. Chỉ có hai khe qua: khe giữa ngắn và lát thép ồn; khe phía tây trải cao su êm nhưng xa hơn. |
| Sàn kim loại (vạch vàng) | Chạy hoặc tiếp đất sau khi nhảy trên sàn này sẽ phát tiếng mà Kẻ Nghe Sàn nghe được. Đi bộ, ngồi và khiêng đồ cồng kềnh thì êm. |
| Khu phân loại (tây bắc) | Kệ thùng phân loại, nhiều đồ nhỏ. |
| Phòng máy ép (đông bắc) | Kiện máy ép (đồ cồng kềnh) và phiếu việc phụ. |
| Hành lang kiểm định (đông, dọc tường) | Lối dài, trải cao su êm, nối phòng máy ép với sảnh mà không đi qua sàn thép. |
| Lối thoát hiểm (góc tây nam) | Cửa thứ hai ra bãi. Đường ra xe dài hơn qua bãi. |

## 3. Quái nguyên bản: Kẻ Nghe Sàn

- **Ngủ** ở hố bảo trì giữa tòa nhà trong `GameConfig.LISTENER_WAKE_DELAY_SEC` đầu ca.
- **Nghe**: host lấy mẫu vị trí người chơi (đã đồng bộ). Người đang ở trên sàn thép mà chạy (tốc độ ngang vượt `LISTENER_RUN_SPEED`) hoặc vừa tiếp đất sau khi rơi sẽ tạo một tiếng động tại chỗ đó.
- **Báo trước**: nó quay đầu về phía tiếng động khoảng 1,1 giây (`FloorListener.TURN_SEC`), mắt chuyển đỏ và phát tiếng rít. Tắt âm vẫn thấy được đầu quay và mắt đổi màu.
- **Lao tới**: chạy nhanh tới **điểm phát tiếng**, không bám theo người. Ai ở trong tầm bắt khi nó tới nơi, hoặc trên đường nó lao, sẽ chết.
- **Lục tìm** quanh điểm đó vài giây rồi bò chậm về hố. Trong lúc lục tìm, tiếng động mới trên sàn thép làm nó quay đầu lại.
- **Búa**: cần 4 cú. Chơi một mình nó chậm hơn và thức muộn hơn.

## 4. Phạm vi bản đầu

- Đã có: bố cục, vật liệu sàn, băng chuyền, lối thoát hiểm, 3 loại đồ nhỏ, 1 đồ cồng kềnh, quái, phiếu việc phụ, khu điều phối, tên Anh–Việt.
- Chọn màn: ca 3 cho chọn Xưởng may, Trạm bơm hoặc Trạm phế liệu. Diễn tập có thể mở thẳng màn này.
- Chưa có: phiếu rủi ro trước khi chọn địa điểm (phase 3), biến thể bố cục theo seed, âm thanh thu sẵn riêng cho quái (dùng âm tạo bằng code trong `Sfx`).
