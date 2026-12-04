# Nghiên cứu thiết kế Lethal Company cho Ca Trực Đêm

**30/11/2026 · Night Shift / Ca Trực Đêm · Đề xuất sau MVP**

Ưu tiên thiết kế cho Ca Trực Đêm là tạo lý do để hai người cần nhau ngay trên map văn phòng hiện có. Thử hợp đồng ba ca, dụng cụ dùng chung và một tình huống cứu nhau trước khi đầu tư vào map sinh ngẫu nhiên hoặc voice. Lấy số lần cả đội tự gọi nhau, cứu nhau hoặc đổi kế hoạch làm thước đo, bên cạnh tỷ lệ hoàn thành chỉ tiêu.

**Mốc đối chiếu.** [Đã xác minh] Lethal Company của Zeekerss ra Early Access ngày 23/10/2023. Bản thông báo phát hành công khai mới nhất tìm được là **V80 – The Blooming Update**, ngày 05/04/2026. Nhánh Steam `public` ghi nhận build **22825947**, ngày 17/04/2026. [Cộng đồng ước tính] Các nguồn theo dõi bản vá và tư liệu chơi gọi build tháng 4 này là **V81**. Báo cáo dùng V80 làm mốc ghi chú chính thức và đối chiếu V81 ở nơi có bằng chứng cụ thể. [Trang Steam](https://store.steampowered.com/app/1966720/Lethal_Company/) · [Thông báo V80](https://store.steampowered.com/news/app/1966720/view/1828894815563326) · [Nhánh Steam public](https://steamdb.info/app/1966720/depots/) · [Lịch sử bản vá V81](https://modsafe.app/lethal-company/history/) · [Video phân tích V81](https://www.youtube.com/watch?v=CpLhVvgmkig)

- **[Đã xác minh]** Thông tin từ thông báo của tác giả, dữ liệu phát hành, tài liệu của nhà cung cấp công nghệ hoặc mã hiện tại của Ca Trực Đêm. Mỗi nguồn chỉ xác nhận phần thuộc phạm vi của nó.
- **[Cộng đồng ước tính]** Số liệu hoặc hành vi do wiki, tác giả mod, người chơi hay video phân tích ghi lại. Một số số liệu là tham số đọc từ game và có thể thay đổi theo phiên bản.
- **[Suy đoán]** Giải thích thiết kế hoặc giả thuyết cần chơi thử. Các con số đề xuất cho Ca Trực Đêm là mốc thử nghiệm.

## A. Nghiên cứu 14 hệ thống

### 1. Vòng lặp chính và hợp đồng nhiều ngày

**[Đã xác minh]** Đội đi thu gom, mang đồ lên tàu, bán để đạt chỉ tiêu và dùng tiền cho các chuyến sau. **[Cộng đồng ước tính]** Chu kỳ thường có ba ngày đi gom và ngày `0` dành cho chuyến bán. Chỉ tiêu khởi đầu là **130 tín dụng**. Giá trị hiện thực khi bán cộng vào tiến độ và số dư đội. Mua đồ dùng số dư. Đội có thể giữ đồ chưa bán qua các chuyến có người sống. Đủ chỉ tiêu thì mở chu kỳ mới với mục tiêu cao hơn. Hết hạn mà thiếu chỉ tiêu thì cả đội bị sa thải, kết thúc lượt chơi và đặt lại tiến trình kinh tế của lượt. [Mô tả của Zeekerss](https://store.steampowered.com/app/1966720/Lethal_Company/) · [Profit Quota](https://lethal-company.fandom.com/wiki/Profit_Quota) · [Credits](https://lethal-company.fandom.com/wiki/Credits)

| Số ngày còn trên giao diện | 3 | 2 | 1 | 0 |
| --- | ---: | ---: | ---: | ---: |
| Tỷ giá mua hiển thị | 30% | 53% | 77% | 100% |
| Tham số ngày trong công thức thưởng ở wiki | 2 | 1 | 0 | −1 |

**[Cộng đồng ước tính]** Wiki ghi công thức từ V80, với `n` là số chỉ tiêu đã hoàn thành, `L` là tổng điểm may mắn của nội thất được ghi nhận từ lần tính trước, `U` là số ngẫu nhiên trong khoảng 0–1 và `C` là đường cong của game.

```text
Q₁ = 130
x = clamp(U − 1,5 × L, 0, 1)
ΔQ = 200 × (1 + n² / 4) × (1 + C(x))
Q kế tiếp = Q hiện tại + ΔQ
Thưởng = max(0, floor((giá trị đã bán − chỉ tiêu) / 5 + 15 × tham số ngày))
```

Ví dụ, khi bỏ riêng ảnh hưởng của đường cong bằng cách đặt `C(x) = 0`, ba chỉ tiêu đầu là **130 → 380 → 780**. Đây là phép minh họa đường cong tăng. Nếu bán được **250** ở ngày `0` khi chỉ tiêu là **130**, công thức thưởng cho **9** tín dụng. Wiki có bài hướng dẫn ghi lệch phần thưởng theo ngày, xem mục E. [Công thức và lịch sử thay đổi](https://lethal-company.fandom.com/wiki/Profit_Quota) · [Tỷ giá theo ngày](https://lethal-company.fandom.com/wiki/Credits) · [Phân tích cũ về bộ đếm thưởng](https://www.reddit.com/r/lethalcompany/comments/18hu8o5)

**[Suy đoán] Vì sao hiệu quả.** Giữ hàng để bán giá cao cũng giữ rủi ro trên tàu. Một ca suôn sẻ tạo ra câu hỏi cho ca sau về số đồ nên giữ và số tiền cần để mua phương án thoát hiểm.

**[Suy đoán] Biến tấu.** Hợp đồng **ba ca** với chỉ tiêu cộng dồn công khai từ đầu. Mỗi ca kê khai ngay tại bãi xe theo giá cố định. Ca sau mở một đơn ưu tiên đã báo trước, ví dụ giao hồ sơ khô để nhận thưởng. Đội cân nhắc mua dụng cụ ngay hoặc giữ quỹ cho ca cuối.

### 2. Kinh tế, cửa hàng và giá trị phế liệu

**[Cộng đồng ước tính]** Mỗi khu có danh mục đồ và trọng số riêng. Sau khi chọn loại, game lấy một giá trong khoảng của món. Với đồ thường, tài liệu cộng đồng và mã mod quan sát hệ số giá **0,4** trên giá trị thô của game. Ở một khu miễn phí, một món cồng kềnh hiếm có trọng số quy đổi khoảng **0,35% mỗi lượt chọn** trong bảng của khu, giá đã quy đổi **80–159** ở mức bán 100%. Tỷ lệ này ứng với lượt chọn loại đồ, nên xác suất thấy ít nhất một món trong cả chuyến còn phụ thuộc số lượt và chỗ đặt. [Dữ liệu khu miễn phí](https://lethal-company.fandom.com/wiki/Assurance) · [Bảng giá phế liệu](https://lethal-company.fandom.com/wiki/Scrap) · [Quan sát hệ số giá của tác giả mod](https://thunderstore.io/c/lethal-company/p/Guff/HaloScrap/v/1.0.0/)

**[Cộng đồng ước tính]** Quỹ dùng chung mở đầu với **60 tín dụng**. Terminal bán dụng cụ tiêu hao, đồ tái sử dụng, nâng cấp tàu và đồ trang trí. Dụng cụ được giao sau khi đặt, còn danh mục nội thất xoay theo chỉ tiêu. Giá cơ sở theo bảng wiki gần V80 gồm bộ đàm **10**, đèn thường **15**, đèn tốt **28**, thang **60**, bàn **70**, dịch chuyển về tàu **375** và súng choáng **400**. **[Đã xác minh]** Zeekerss từng bổ sung điểm may mắn từ nội thất đặt trên tàu vào phép tính mức tăng chỉ tiêu. [Credits](https://lethal-company.fandom.com/wiki/Credits) · [Store](https://lethal-company.fandom.com/wiki/Store) · [Thông báo chính thức, mục kỷ niệm một năm](https://steamcommunity.com/app/1966720/announcements/)

**[Suy đoán] Vì sao hiệu quả.** Giá món đồ có nghĩa vì đội nhìn thấy nó đổi thành một lựa chọn cụ thể. Hai đèn rẻ giúp chia đội, còn giữ tiền cho thiết bị cứu hộ có thể cứu cả chuyến. Đồ trang trí giúp đội cùng xây một nơi quay về và có thêm một khoản phải cân nhắc.

**[Suy đoán] Biến tấu.** Mở quầy vật tư trên xe với ba món thử nghiệm gồm phấn kho **10**, chèn cửa **20** và đèn công trường **30**. Đặt đơn giá khác nhau theo loại hàng ưu tiên của ca, công bố ở xe trước khi xuống để cả nhóm chủ động chọn tuyến.

### 3. Khu vực, thời tiết, ngoài trời và căn cứ

**[Cộng đồng ước tính]** Mỗi điểm đến ghép một ngoại cảnh nhận diện được với bảng xác suất nội thất, vật phẩm và sinh vật. Phí định tuyến dùng quỹ đội. Nhãn rủi ro, chi phí, số đồ, kích thước và đường vận chuyển là các biến riêng. Ví dụ từ wiki cộng đồng gần V80, dải dưới đây là số đồ thường ghi trong cấu hình khu, còn đồ đặc biệt và các biến thể nội thất có thể thay đổi tổng thực tế. [Danh mục khu và bảng dữ liệu](https://lethal-company.fandom.com/wiki/Moons) · [Đồ đặc biệt ngoài bảng](https://lethal-company.fandom.com/wiki/Scrap)

| Khu của Lethal Company | Phí (tín dụng) | Rủi ro | Đồ thường | Trần power trong / ngoài |
| --- | ---: | --- | ---: | ---: |
| Assurance | 0 | C | 13–15 | 6 / 8 |
| March | 0 | B | 13–16 | 14 / 12 |
| Rend | 550 | A | 18–25 | 10 / 6 |
| Artifice | 1.500 | S++ | 26–30 | 13 / 13 |

**[Cộng đồng ước tính]** Mưa tạo vũng lún, sương làm mất mốc định hướng, ngập đổi đường rút, giông đe dọa người mang đồ dẫn điện và nhật thực có thể đưa sinh vật nguy hiểm ra sớm. Đội đọc dự báo khi lên tuyến. Nội thất dồn người vào cửa, nhánh cụt và góc khuất. Ngoài trời buộc đội chuyển đồ qua khoảng hở, đối mặt thời tiết và sinh vật theo thời điểm. Tàu gom đồ, sạc pin, quan sát bản đồ và rời khu. **[Đã xác minh]** V80 thay đổi lớn ngoại cảnh một điểm đến, đồng thời thêm phòng vào một bộ nội thất. [Weather](https://lethal-company.fandom.com/wiki/Weather) · [The Ship](https://lethal-company.fandom.com/wiki/The_Ship) · [Thông báo V80](https://steamcommunity.com/app/1966720/announcements/)

**[Suy đoán] Vì sao hiệu quả.** Tuyến kiếm đồ tốt trong nhà có thể thành tuyến rút tệ ngoài sân. Căn cứ giữ nhịp thở giữa hai kiểu rủi ro và cho người ở lại một nhiệm vụ.

**[Suy đoán] Biến tấu.** Chọn một trong hai lệnh việc cùng tòa nhà như kiểm kê hành chính và dọn kho sau mất điện. Biến thể bãi xe dùng đèn cổng chập chờn hoặc đoạn sàn trơn có biển báo, giữ nguyên hình học và cho đội đọc tình trạng trước ca.

### 4. Sinh nội thất bằng mô-đun và đồng bộ bản đồ

**[Đã xác minh]** Tài liệu DunGen mô tả quy trình dựng tuyến chính từ mô-đun có điểm nối tương thích, quay lui hoặc thử lại khi ghép thất bại, sau đó thêm nhánh và có thể nối thêm vòng. Tính năng khóa–chìa của công cụ có quy tắc đặt chìa phía có thể tiếp cận trước khóa. **[Cộng đồng ước tính]** Lethal Company dùng DunGen để ghép phòng, hành lang và các bố cục nội thất khác nhau. Cửa chính và các lối thoát hiểm bên ngoài nối với điểm vào trong nội thất. Cửa khóa thường có chìa hoặc dụng cụ mở khóa mất **30 giây**. Cửa an ninh có thể thao tác qua terminal. Bẫy, hố, luồng hơi và vị trí đồ tạo thêm nút thắt. Bảo đảm đường nối của công cụ chỉ xác nhận phần ghép cấu trúc. Tài liệu cộng đồng ghi nhận những vị trí mà dịch chuyển có thể đưa người vào vùng kẹt hoặc nguy hiểm. [Dungeon Flow của DunGen](https://dungen-docs.aegongames.com/latest/core-concepts/dungeon-flow/) · [Quy tắc khóa–chìa của DunGen](https://dungen-docs.aegongames.com/latest/advanced-features/lock-key-system/) · [Nội thất](https://lethal-company.fandom.com/wiki/Interior) · [Cửa](https://lethal-company.fandom.com/wiki/Door) · [Các vị trí dịch chuyển bất lợi](https://lethal-company.fandom.com/wiki/Inverse_teleporter)

**[Cộng đồng ước tính]** Hướng dẫn spawn ghi nhận seed của lượt. Tác giả mod tải map cho V81 ghi nhận `RoundManager.GenerateNewLevelClientRpc` khởi tạo sinh nội thất bất đồng bộ bằng DunGen. [Suy đoán] Hai quan sát phù hợp với cách host phát dữ liệu lượt để các máy dựng nội thất một cách lặp lại được, rồi đồng bộ các thực thể động riêng. Chi tiết payload, thời điểm xác nhận tải xong và quy tắc game áp dụng cho từng khóa vẫn cần tái kiểm chứng. [Hướng dẫn quan sát seed và đồ](https://steamcommunity.com/sharedfiles/filedetails/?id=3117682143) · [Phân tích của tác giả mod V81](https://github.com/mariusvn/LC-DungeonLoadingOptimizer)

**[Suy đoán] Vì sao hiệu quả.** Mốc ngoài trời giúp cả nhóm hẹn nhau. Phòng mới và lối vòng làm thông tin của người đi trước có giá trị, đồng thời tạo cơ hội hiểu nhầm khi hai người gọi các hành lang giống nhau.

**[Suy đoán] Biến tấu.** Thử đổi trạng thái hai cửa và vị trí đồ trước. Bước tiếp theo ghép **2–3 cụm** văn phòng đã dựng tay quanh hành lang và bãi xe cố định. Host phát danh sách cụm, mã cửa, điểm gắn và seed để tái hiện lỗi. Duyệt đồ thị từ cửa chính với cửa khóa đang đóng, thu chìa có thể tới rồi duyệt lại. Kiểm tra thêm độ rộng cho đồ cồng kềnh, đường đi của quái, điểm xuất hiện và lối rút trong thực tế.

### 5. Phân bố đồ, trọng lượng và sức chứa

**[Cộng đồng ước tính]** Game chọn số món theo dải từng khu, bốc loại theo trọng số rồi gán vào điểm đặt phù hợp. Ví dụ nhóm vị trí trên bàn giới hạn loại đồ có thể xuất hiện. V80 mở thêm điểm đồ ở cuối hành lang theo ghi chú chính thức. Người chơi có **4 ô thường**. Món hai tay dùng một ô và khóa truy cập các ô khác khi đang cầm, nên có thể mang kèm tối đa **3 món** đã cất. Đồ nặng làm chậm và kéo giảm hiệu quả di chuyển. Đo cộng đồng ở bản 2024 quan sát tốc độ còn khoảng **57% ở 80 lb**, **50% ở 105 lb** so với mốc 0 lb trong phép thử đó. Một số món thu gom còn dùng được, ví dụ vật phát tiếng có thể dùng làm tín hiệu, một vật liệu lấy khỏi ổ điện làm thay đổi ánh sáng trong khu. [Hướng dẫn điểm spawn](https://steamcommunity.com/sharedfiles/filedetails/?id=3117682143) · [Thông báo V80](https://steamcommunity.com/app/1966720/announcements/) · [Scrap và đồ hai tay](https://lethal-company.fandom.com/wiki/Scrap) · [Thử nghiệm tốc độ theo cân nặng](https://www.youtube.com/watch?v=QaQ3x4OWivA)

**[Suy đoán] Vì sao hiệu quả.** Một món giá cao nhưng cồng kềnh khiến người vận chuyển phải tin người mở đường. Chồng đồ cạnh lối ra tạo điểm bàn giao, đồng thời tạo cớ quay lại khi trời đã tối.

**[Suy đoán] Biến tấu.** Dùng giới hạn một món hiện có để thử hộ tống. Người thứ hai gắn đai hỗ trợ ở điểm bàn giao. Host bật một mức tốc độ khi họ giữ khoảng cách và nhả đai khi một người rời. Một món khác có thể đem nộp hoặc cắm ở bảng điện để bật sáng một đoạn đường trong thời gian ngắn.

### 6. Quái, quy luật sinh và cách đọc tín hiệu

**[Cộng đồng ước tính]** Nội thất, ngoài trời ban ngày và ngoài trời về đêm có nhóm sinh vật và trần power riêng. Ở mỗi đợt, đường cong thời gian của khu chi phối số lần chọn. Điều kiện lọc gồm giới hạn từng loài, tổng power còn lại và cửa sổ xuất hiện. Sau đó trọng số của nhóm đủ điều kiện quyết định kết quả. Bên trong, tiếng ống thông gió có thể báo một lượt sinh sắp tới. Khu Assurance có trần trong nhà **6**. Hai loài giá **3 power** mỗi loài lấp cả ngân sách đó. **[Đã xác minh]** V80 thay đổi cách làm tròn số lượt sinh trong nhà và thêm giới hạn số loài khác nhau tại một số khu. [Phân tích thuật toán cộng đồng](https://lethal-company.fandom.com/wiki/Mechanics) · [Dữ liệu Assurance](https://lethal-company.fandom.com/wiki/Assurance) · [Thay đổi V80](https://steamcommunity.com/app/1966720/announcements/) · [Video phân tích sinh, nghe và nhìn](https://www.youtube.com/watch?v=Jy1-uFFi4Xk)

| Hành vi nguồn | Dấu hiệu và cách đối phó trong Lethal Company |
| --- | --- |
| Bám tiếng động ngoài trời | Đi về phía nguồn tiếng như giọng nói hoặc bước chân. Nghe tiếng di chuyển, báo đội từ trước và hạ tiếng khi đi qua vùng quét. [Bảng âm thanh](https://lethal-company.fandom.com/wiki/Audible_Sounds) |
| Dừng khi có người nhìn | Một người giữ tầm nhìn để người kia lùi qua cửa. Có các pha nghỉ khoảng **15 giây** theo wiki, tạo cửa sổ di chuyển. [Phân tích hành vi](https://lethal-company.fandom.com/wiki/Coil-Head) |
| Áp sát lưng và phản ứng với ánh nhìn | Liếc thấy có thể khiến nó lùi, nhìn chằm chằm có thể kích động. Bạn đi cùng kiểm tra góc sau và gọi chuyển hướng. [Phân tích hành vi](https://lethal-company.fandom.com/wiki/Bracken) |
| Bám một mục tiêu | Tín hiệu phần lớn thuộc góc nhìn của nạn nhân. Có chỉ số liên quan ở một mình trong phép chọn mục tiêu. Một trạng thái truy đuổi được wiki ghi khoảng **20 giây**. Đội hẹn điểm đón hoặc điều người dẫn đường. [Phân tích chọn mục tiêu](https://lethal-company.fandom.com/wiki/Ghost_Girl) |
| Canh đường về vào cuối ngày | Đọc bước chân hoặc chuyển động ngoài sân, chọn vật chắn và đổi tuyến thay vì giữ đường ngắn nhất. Thời điểm còn phụ thuộc khu và thời tiết. [Nhóm sinh vật ngoài trời](https://lethal-company.fandom.com/wiki/Outdoor) · [Thời tiết](https://lethal-company.fandom.com/wiki/Weather) |

**[Suy đoán] Vì sao hiệu quả.** Mỗi luật đòi hỏi một phản xạ khác nhau. Hai người có thể cùng nhìn một hành lang nhưng người thì muốn lao qua, người thì muốn tắt tiếng. Sợ đến từ việc phải chọn phản xạ trong lúc thiếu thông tin.

**[Suy đoán] Biến tấu.** Thử **Xe đẩy kiểm kê** ở mục D. Nó phản ứng với các lượt đi qua một vạch sàn, làm đội thay cách vận chuyển thay vì học một biến thể khác của ma-nơ-canh. Khi phối hợp hai loại, dùng ngân sách để giữ tối đa hai mối đe dọa chủ động trong đoạn thử và kiểm tra còn cửa sổ phản ứng ở ít nhất một tuyến.

### 7. Đồng hồ và áp lực rút lui

**[Cộng đồng ước tính]** Wiki ghi mốc mô phỏng **07:40–00:00**, dài **700 giây thực** với nhịp **1,4 phút trong game mỗi giây thực**. Mốc 07:40 gắn với tải khu. Một số hướng dẫn mô tả người chơi bắt đầu vào khoảng 08:00. Đồng hồ hữu ích khi ở ngoài, nên người trong nhà dễ ước lượng sai. Hoàng hôn thay ánh sáng và đường cong sinh vật ngoài trời. Đội có thể chủ động rời sớm, tàu tự rời lúc nửa đêm và người còn bên ngoài bị bỏ lại. Ngoại lệ là khu bán hàng, nơi thời gian trong ngày đứng yên. [Time](https://lethal-company.fandom.com/wiki/Time) · [The Ship](https://lethal-company.fandom.com/wiki/The_Ship) · [Hướng dẫn ghi mốc 08:00](https://game.lb-product.com/en/games/lethal-company/guides/lethal-company_beginner-guide)

**[Suy đoán] Vì sao hiệu quả.** Giá của một phút tăng khi đường rút khó hơn. Người ở sâu trong phòng có thể nghĩ mình còn dư giờ, trong khi người ở sân đã thấy chuyến gom cuối sẽ mất cả quãng chạy.

**[Suy đoán] Biến tấu.** Trên vòng **300 giây** của Ca Trực Đêm, thử mốc **90 giây còn lại** báo đợt thu cuối và **30 giây** báo xe chuẩn bị. Dùng đèn cổng và bảng thời gian ngoài sảnh để đội truyền tin. Báo hết giờ vẫn có biểu tượng và thông tin ở cả hai ngôn ngữ. [GameConfig của Ca Trực Đêm](../core/game_config.gd)

### 8. Giao tiếp và phân vai

**[Cộng đồng ước tính]** Voice theo khoảng cách cho người bên cạnh nghe trực tiếp, còn bộ đàm nối người đã bật thiết bị ở xa nhau. Người gửi giữ nút nói và người nhận có thể nghe khi radio bật trong túi. Bộ đàm giá cơ sở **10 tín dụng một chiếc** theo wiki gần V80. Người ở tàu chuyển mục tiêu trên màn hình radar, xem dấu nguy hiểm và gửi lệnh bằng mã cho cửa an ninh hoặc tạm vô hiệu hóa một số bẫy. Ở một số nội thất tín hiệu theo dõi suy yếu. **[Đã xác minh]** V70 thêm camera mặt người chơi trên terminal, V80 thêm ô dụng cụ giúp radio đỡ cạnh tranh với ô chở đồ. [Walkie-Talkie](https://lethal-company.fandom.com/wiki/Walkie-Talkie) · [Hướng dẫn trực màn hình](https://lethal-company.fandom.com/wiki/Guide%3ACamera_duty) · [Thông báo V70 và V80](https://steamcommunity.com/app/1966720/announcements/)

**[Suy đoán] Vì sao hiệu quả.** Người quan sát biết họ đang đứng cạnh gì, còn người đi hiện trường biết họ nhìn thấy gì. Độ lệch giữa hai góc nhìn tạo ra hướng dẫn sai, khoảng lặng khi mất liên lạc và tiếng cười khi cả đội ghép lại câu chuyện.

**[Suy đoán] Biến tấu.** Giữ Discord và cho người trực xe xem bảng trạng thái theo khu, chỉ hiện điểm an toàn hoặc công tắc đang có điện. Thêm ba tín hiệu có phụ đề như **Tập kết**, **Chờ cửa** và **Rút lui**. Một người tại xe có thể bật đèn hành lang theo yêu cầu của bạn trong nhà. Vai trực là việc ngắn có thể đổi người.

### 9. Cái chết, đồ rơi và hồi sinh

**[Cộng đồng ước tính]** Khi chết, người chơi thường làm rơi đồ tại chỗ. Đội có thể lấy lại đồ, đưa xác nguyên vẹn lên tàu để giảm phí, hoặc rời đi ngay. Wiki ghi phí **8% số dư đội cho mỗi người chết** khi đã thu hồi xác, và thêm **12 điểm phần trăm** khi bỏ xác, thành **20%**. Ví dụ một người chết khi quỹ có 200 tín dụng làm mất **16** hoặc **40**. Nếu cả đội chết trong chuyến, kho phế liệu trên tàu mất, gồm cả hàng tích từ các chuyến trước. Người chết xem đồng đội rồi hồi sinh khi tàu về quỹ đạo. Nếu mọi khán giả bỏ phiếu rời sớm, người sống nhận cảnh báo trước **một giờ trong game**. Thất bại chỉ tiêu mới kết thúc toàn bộ lượt hợp đồng. [Player Body](https://lethal-company.fandom.com/wiki/Player_Body) · [Credits](https://lethal-company.fandom.com/wiki/Credits) · [Time](https://lethal-company.fandom.com/wiki/Time) · [Tường thuật chơi V81](https://www.reddit.com/r/lethalcompany/comments/1spmiiv/just_got_the_game/)

**[Suy đoán] Vì sao hiệu quả.** Đồ rơi tạo một mục tiêu cứu vãn ngay giữa ca, xác biến việc cứu đồng đội thành quyết định có chi phí. Mất toàn bộ kho sau một lần chết dễ khiến người chơi solo hoặc đội mới ngại mạo hiểm.

**[Suy đoán] Biến tấu.** Người chết rơi **thẻ chấm công** tại vị trí hợp lệ gần nhất. Trả thẻ về xe nhận khoản hoàn cố định nhỏ. Nếu cả đội gục, mất phần thu của ca đang chơi. Tiền từ ca trước đã kê khai vẫn nằm trong sổ hợp đồng. Hồi sinh khi sang ca sau và giữ chế độ xem đồng đội hiện tại.

### 10. Dụng cụ và quyết định dùng dụng cụ

**[Cộng đồng ước tính]** Các giá dưới đây là giá cơ sở theo wiki, pin tính theo giây thực. **[Đã xác minh]** V80 thêm một ô cho phần lớn dụng cụ mua được. Theo Zeekerss, cạnh tranh trực tiếp với ô đồ trước đó khiến nhiều đội bỏ dùng trang bị. [Ghi chú V80](https://steamcommunity.com/app/1966720/announcements/) · [Bảng cửa hàng](https://lethal-company.fandom.com/wiki/Store) · [Item Bar](https://lethal-company.fandom.com/wiki/Item_Bar)

| Dụng cụ | Giá và giới hạn tham khảo | Quyết định trong vòng chơi |
| --- | --- | --- |
| Đèn thường / đèn tốt | **15 / 28** tín dụng, pin khoảng **140 / 300 giây**. [Đèn và pin](https://lethal-company.fandom.com/wiki/Pro-flashlight) | Chia đèn để tách đội hay cấp đèn bền cho người đi sâu. |
| Máy quét | Khả năng sẵn có. Đánh dấu đồ, điểm mốc, sinh vật trong tầm, hiện tổng giá trị các món quét được. [Echo Scanner](https://lethal-company.fandom.com/wiki/Employee#Echo_Scanner) | So sánh giá trị giữa các tuyến, nhận diện mốc trong bóng tối. |
| Thang kéo | **60**, cao tới khoảng **9 m**, thu sau khoảng **18 giây** theo mô tả cửa hàng. [Store](https://lethal-company.fandom.com/wiki/Store) | Mở một đường đi tạm và hẹn người qua đúng lúc. |
| Súng choáng | **400**, cần duy trì tia, hồi khoảng **5 giây** sau ngắt. [Zap Gun](https://lethal-company.fandom.com/wiki/Zap_gun) | Một người giữ mục tiêu để người kia kéo đồng đội hoặc lấy đồ. |
| Chìa khóa / dụng cụ mở khóa | Chìa nhặt được và dùng một lần. Dụng cụ giá **20**, mở trong **30 giây** và dùng lại. [Door](https://lethal-company.fandom.com/wiki/Door) · [Lockpicker](https://lethal-company.fandom.com/wiki/Lockpicker) | Giữ chìa cho đường rút, chờ mở hoặc đi vòng. |
| Bộ đàm | **10** mỗi chiếc theo bảng gần V80. Liên lạc hai đầu cần thiết bị bật. [Walkie-Talkie](https://lethal-company.fandom.com/wiki/Walkie-Talkie) · [Store](https://lethal-company.fandom.com/wiki/Store) | Chia đội có điều phối và giao việc cho người trực. |
| Thiết bị dịch chuyển | Về tàu **375**, hồi **10 giây**. Chiều vào **425**, chọn điểm trong nội thất và để đồ lại theo quy tắc thông thường. Thời gian hồi chiều vào có số liệu mâu thuẫn, xem mục E. [Dịch chuyển về tàu](https://lethal-company.fandom.com/wiki/Teleporter) · [Dịch chuyển chiều vào](https://lethal-company.fandom.com/wiki/Inverse_teleporter) | Đổi đồ lấy an toàn hoặc đổi thông tin lấy đường tắt. |

**[Suy đoán] Vì sao hiệu quả.** Dụng cụ tốt thay đổi việc một người có thể làm cho người khác trong vài giây. Nếu mua một món đồng nghĩa mất quá nhiều năng lực chở hàng, đội sẽ bỏ dụng cụ và mất luôn tình huống phối hợp mà món đó tạo ra.

**[Suy đoán] Biến tấu.** Đèn công trường có góc chiếu cố định, một người đặt để người kia dùng vùng sáng khi vận chuyển. Phấn kho đặt dấu ở ngã rẽ và tự hết sau ca, giúp người sau nối tuyến. Thử cho tương tác với dụng cụ từ điểm đặt hoặc vị trí thao tác trước khi mở rộng túi đồ.

### 11. Âm thanh và không khí

**[Đã xác minh]** V80 làm lại âm và hoạt ảnh cửa chính để người hai phía thấy hoặc nghe được việc qua cửa, đồng thời làm rõ âm và hình lúc tàu đến hoặc đi. **[Cộng đồng ước tính]** Tiếng bò trong ống thông gió tăng dần trước khi sinh vật xuất hiện. Bước chân, tiếng thở, tiếng nhiễu bộ đàm và âm do trạng thái sợ có thể truyền các thông tin khác nhau. Có âm chỉ người bị nhắm nghe thấy. Giọng nói và tiếng động của đội cũng có thể bị sinh vật nghe. [Thông báo V80](https://steamcommunity.com/app/1966720/announcements/) · [Cơ chế vent](https://lethal-company.fandom.com/wiki/Mechanics) · [Fear](https://lethal-company.fandom.com/wiki/Fear) · [Âm thanh có thể kích thích AI](https://lethal-company.fandom.com/wiki/Audible_Sounds)

**[Suy đoán] Vì sao hiệu quả.** Tiếng cửa và chân giúp dự báo hành động. Khoảng lặng cho đội nghe người bên cạnh rồi lấp khoảng trống bằng suy đoán. Khi một người hoảng vì tiếng mình nghe còn người kia bình tĩnh vì thiếu tín hiệu, đàm thoại tự tạo nhịp hài.

**[Suy đoán] Biến tấu.** Dùng tiếng bánh xe cạ đúng lúc Xe đẩy kiểm kê đổi pha. Dùng một tiếng rơ-le riêng cho báo động cổng. Cho đèn nháy hoặc phụ đề đỡ phụ thuộc vào mức âm lượng. Âm trang trí dùng dữ liệu có sẵn trên mỗi máy, còn tín hiệu có hậu quả gắn với pha do host xác nhận. [Quy ước âm thanh và mạng](CONVENTIONS.md)

### 12. Mạng, quyền sở hữu và lỗi đồng bộ

**[Đã xác minh]** Bản phân phối có thư viện Unity Netcode for GameObjects và Facepunch Transport. Zeekerss ghi rõ V80 sửa lệch thời điểm hiển thị đồ thu được giữa người chơi, đồng thời gắn thông báo với lúc thả đồ trong tàu. **[Cộng đồng ước tính]** Hướng dẫn mod cho thấy mô hình `NetworkObject`, hành động server/client và chuyển quyền điều khiển AI sang client phù hợp cho một số sinh vật. Dữ liệu sinh cấp độ đi qua RPC khởi tạo. Phế liệu là thực thể động, có trạng thái cầm/thả, vị trí và giá trị phải được đồng bộ. Có bằng chứng host điều phối phiên và một số quyết định, cùng bằng chứng quyền AI có thể chuyển. Phần phân quyền chính xác của mọi thao tác nhặt và AI trong V81 vẫn cần đo riêng. [Tệp thay đổi bản Steam](https://steamdb.info/patchnotes/22653076/) · [Sửa đồng bộ V80](https://steamcommunity.com/app/1966720/announcements/) · [Tài liệu tác giả mod về đối tượng mạng](https://lethal.wiki/dev/advanced/networking/objects) · [Mã AI theo quyền sở hữu](https://lethal.wiki/dev/apis/lethallib/custom-enemies/coding-ai) · [Phân tích RPC tải map V81](https://github.com/mariusvn/LC-DungeonLoadingOptimizer)

**[Cộng đồng ước tính]** Changelog mod ghi các trường hợp khách mới chưa nhận đúng đồ trên tàu hoặc thấy vị trí người chơi lệch. Bài đăng cộng đồng về nhánh thử trước phát hành V80 còn ghi đồ rơi khi dịch chuyển bị lệch vị trí, thời tiết khác giữa host và client khi tải lượt, và quái lệch với thang máy đang chạy. Các ví dụ xác định tình huống cần kiểm thử, với trạng thái trên build `public` tháng 4 cần đối chiếu riêng. [Changelog của tác giả GeneralImprovements](https://old.thunderstore.io/c/lethal-company/p/ShaosilGaming/GeneralImprovements/v/1.4.0/) · [Bản ghi cộng đồng từ nhánh thử](https://steamcommunity.com/app/1966720/discussions/0/802343728582946328/)

**[Suy đoán] Vì sao ảnh hưởng trải nghiệm.** Pha bỏ chạy còn vui khi cả đội đồng ý mình vừa thấy gì. Một món đồ nhân đôi hoặc xe đi ở hai thời điểm khác nhau làm quyết định của người chơi mất ý nghĩa.

**[Suy đoán] Biến tấu.** Giữ quyền điều khiển chuyển động người chơi như hiện tại. Host chốt AI, tiền, cửa, cái chết và chuyến xe. Gắn giao dịch với mã hợp đồng, mã ca, mã món và số thứ tự để một yêu cầu lặp chỉ có một kết quả. Gửi danh sách mô-đun một lần khi tải, cập nhật trạng thái đáng tin cậy theo sự kiện, đồng bộ chuyển động qua kênh tần suất cao hiện có. Dùng ảnh chụp trạng thái gọn ở đầu ca và nhật ký host để tìm lệch. Cho tối thiểu hai instance kiểm tra tranh nhặt, thả lúc mất kết nối, đúng hạn xe rời, và tải lại liên tiếp. [Quy ước mạng dự án](CONVENTIONS.md) · [Godot High-level Multiplayer](https://docs.godotengine.org/en/stable/tutorials/networking/high_level_multiplayer.html)

### 13. Độ khó cho một đến bốn người

**[Đã xác minh]** Steam công bố chế độ một người và co-op, với nhóm mặc định tối đa bốn người. **[Cộng đồng ước tính]** Các bảng đồ và trần power được mô tả theo khu. Công thức chỉ tiêu công bố trong wiki dùng số lần đạt và điểm may mắn. Ba hệ thống này có cùng bộ thông số cơ bản giữa các quy mô đội trong nguồn đối chiếu. Một số hành vi riêng có điều chỉnh theo ngữ cảnh solo hoặc người sống cuối, như cảnh báo và thời gian xử lý một hiệu ứng trong ghi chú nhánh thử. Quy mô đội vẫn đổi số tay chở đồ, góc quan sát, người có thể trực radar và khả năng giữ kho khỏi mất khi cả đội gục. [Steam](https://store.steampowered.com/app/1966720/Lethal_Company/?cc=us&l=english) · [Bảng khu](https://lethal-company.fandom.com/wiki/Moons) · [Công thức chỉ tiêu](https://lethal-company.fandom.com/wiki/Profit_Quota) · [Quan sát của cộng đồng trên nhánh thử](https://steamcommunity.com/app/1966720/discussions/0/802343728582946328/)

**[Đã xác minh] Ca Trực Đêm hiện tại.** Hai hoặc ba người online gặp **2 ma-nơ-canh**, bốn người gặp **3**, thức theo các mốc **20/50/80 giây**. Solo offline gặp **1**, thức sau **30 giây**, tốc độ **75%**. Chỉ tiêu dựa vào **50% tổng giá trị đồ sinh ra** online hoặc **35%** solo, làm tròn theo bước **10**. Bản đồ trong mã là một tầng với 12 phòng. [GameConfig](../core/game_config.gd) · [Logic chỉ tiêu](../levels/greybox_level.gd) · [Bản đồ Greybox 01](../levels/greybox_01/greybox_01.gd)

**[Suy đoán] Vì sao hiệu quả.** Thêm người tạo thêm lựa chọn chia nhóm, thêm mắt quan sát và thêm cơ hội gây nhiễu lẫn nhau. Một xác suất chết có vẻ hợp lý trong đội bốn người tạo tác động lớn khi đội chỉ có một người.

**[Suy đoán] Biến tấu.** Khóa cấu hình khó theo số người lúc bắt đầu ca, tính lại ở ca kế tiếp nếu còn đủ người online. Dùng một phiên bản solo có thao tác hẹn giờ thay cho nhiệm vụ buộc hai người bấm đồng thời. Khi thử, chia dữ liệu theo bốn cấu hình **1 offline, 2, 3, 4 online** và xem số chuyến bàn giao, phần trăm đồ tới xe, vị trí chết và tỷ lệ bỏ lại.

### 14. Sức lan truyền và phàn nàn của người chơi

**[Đã xác minh]** SteamDB ghi đỉnh **240.817 người chơi đồng thời** ngày 03/12/2023, khoảng sáu tuần sau ngày phát hành. Bài phỏng vấn trực tiếp Zeekerss kể quá trình một nhà phát triển xây kinh dị qua các dự án trước và nhật ký phát triển. Những số bán hàng được dẫn lại trong bài phỏng vấn là ước lượng từ review. [SteamDB Charts](https://steamdb.info/app/1966720/charts/) · [Phỏng vấn Zeekerss trên Push to Talk](https://www.pushtotalk.gg/p/how-lethal-company-sold-10-million-copies) · [Phỏng vấn Zeekerss trên GamesRadar](https://www.gamesradar.com/games/horror/life-after-lethal-company-solo-creator-zeekerss-says-weirdly-not-a-lot-has-changed-after-one-of-the-biggest-indie-hits-in-recent-memory-and-he-still-has-a-good-handful-of-ideas-for-games/)

**[Suy đoán] Vì sao dễ xem và dễ kể lại.** Người mới xem hiểu trong vài giây ai đang cố mang gì đi đâu. Một người chạy vì sợ, người khác tưởng được bảo chạy theo, còn người ở tàu chưa hiểu lý do. Cả ba góc nhìn có thể tự tạo mở đầu, bất ngờ và kết quả trong một đoạn ngắn. Voice theo khoảng cách làm việc biến mất giữa câu đặc biệt dễ nhận ra trên stream. Mức đóng góp riêng của voice, video ngắn và streamer vào tăng trưởng chưa có dữ liệu nhân quả. [Phỏng vấn tác giả và bối cảnh lan truyền](https://www.pushtotalk.gg/p/how-lethal-company-sold-10-million-copies) · [Ghi nhận biên tập về co-op và voice](https://www.pcgamer.com/games/the-top-100-pc-games-2025/)

**[Cộng đồng ước tính]** Chủ đề lặp lại trong thảo luận gồm bị phạt quá nặng khi solo, mất đồ tích nhiều ngày sau một lỗi, đường tối ưu lặp lại khi đã thuộc map, và khó chơi với người lạ hoặc lệch mod. Các bài đăng minh họa phản hồi, với mức phổ biến toàn cộng đồng chưa được đo. [Phản hồi solo](https://www.reddit.com/r/lethalcompany/comments/1918ibk) · [Phản hồi về độ lặp](https://www.reddit.com/r/lethalcompany/comments/1wsnhk5/who_else_misses_prime_lethal_company/) · [Phản hồi về phòng công khai](https://steamcommunity.com/app/1966720/discussions/0/4034726898981124248/)

**[Suy đoán] Biến tấu.** Màn kết quả kể lại tối đa **3 sự kiện** mà host đã chốt, ví dụ ai mở đèn đúng lúc, món nặng nào về cuối và ai đã lên xe. Cho đội thử các đơn việc khác nhau ngay cùng mặt bằng để đổi vai sớm. Trong buổi chơi, yêu cầu từng người kể lại một khoảnh khắc sau ca và đối chiếu với mốc sự kiện để biết thứ gì tự nhiên đáng nhớ.

## B. Khoảng cách giữa hai dự án

**Cao / Trung / Thấp** thể hiện mức tác động dự kiến đến quyết định của đội trong 4–6 giai đoạn đầu. **S** khoảng 1–3 ngày công, **M** khoảng 4–7 ngày công, **L** từ 8 ngày công hoặc có phụ thuộc lớn. Điểm công áp dụng cho phần thu nhỏ được nêu trong bảng và tính cả kiểm tra. Các mức là [Suy đoán] dùng để xếp việc. Hiện trạng dựa trên mã và quy ước dự án. [Cấu hình hiện tại](../core/game_config.gd) · [Map hiện tại](../levels/greybox_01/greybox_01.gd) · [Luật kết thúc vòng](../features/round/round_manager.gd) · [Kế hoạch MVP](MVP_PLAN.md) · [Quy ước dự án](CONVENTIONS.md)

| Cơ chế | Lethal Company | Ca Trực Đêm hiện có | Quan trọng | Độ khó |
| --- | --- | --- | --- | --- |
| Hợp đồng nhiều ngày | Chỉ tiêu tích qua ba chuyến, bán và mở chu kỳ mới | Chỉ tiêu từng vòng, chơi lại từ đầu | Cao | M |
| Quỹ và cửa hàng | Tiền đội, dụng cụ, nâng cấp, nội thất | Giá trị chuyến hiện tại, chưa tích tiền | Cao | M |
| Khu vực và thời tiết | Nhiều điểm đến, phí tuyến, nguy hiểm ngoài sân | Một văn phòng và bãi xe. Có nền cho biến thể theo ca | Trung | S cho một biến thể sân |
| Sinh nội thất | Phòng ghép và nhiều kiểu nội thất | Một tầng 12 phòng dựng tay | Trung | L cho mẫu ghép cụm |
| Tổ chức vận chuyển | Bốn ô, cân nặng, đồ hai tay | Một món mỗi người, 15 món thường và 2 món cồng kềnh | Cao | M cho bàn giao hoặc hỗ trợ đồ nặng |
| Quái và phối hợp | Nhiều luật, nhiều nhóm sinh, giới hạn power | Ma-nơ-canh thật lẫn giả với luật ánh nhìn và vùng sáng | Cao | M cho một loại mới |
| Nhịp cuối ca | Ngày đêm và tàu tự rời | 300 giây, tài xế giữ G 3 giây, xe tự rời khi hết giờ | Cao | S cho hai mốc báo rút |
| Thông tin và trực xe | Voice gần, radio, màn hình và cửa từ xa | Discord và tài xế, chưa có bảng trạng thái khu | Cao cho vai trực xe, Thấp cho voice trong game | M cho bảng và tín hiệu, L cho voice |
| Cái chết và cứu vãn | Đồ rơi, thu xác giảm phí, hồi sinh giữa ngày | Rơi đồ khi chết, xem đồng đội, bỏ lại tính là chết | Cao | S cho thẻ chấm công và hồi sinh đã có cơ chế tải ca |
| Dụng cụ phối hợp | Đèn, quét, thang, khống chế và dịch chuyển | Đèn pin cá nhân và cửa, vật phẩm chủ yếu để nộp | Cao | M cho chèn cửa và đèn đặt |
| Âm thanh báo hành vi | Âm định hướng, cảnh báo riêng, tiếng đội | Bước chân, chập chờn, nhạc truy đuổi | Cao | S khi dùng âm sẵn có hoặc tạo trong dự án |
| Tính nhất quán mạng | Host điều phối với quyền sở hữu tùy đối tượng | ENet, host chốt luật, client điều khiển chuyển động | Cao | M cho sự kiện có mã ca và kiểm thử giao dịch |
| Độ khó theo nhóm | Cấu hình khu chung, một số hành vi có ngoại lệ | Solo offline riêng, số quái và chỉ tiêu đã có tham số | Cao | S để hiệu chỉnh sau chơi thử |
| Khoảnh khắc dễ kể lại | Tín hiệu khác nhau theo góc nhìn, rút lui và hậu quả rõ | Có xem đồng đội và kết quả, thiếu tóm tắt các pha phối hợp | Trung | S cho hai hoặc ba dấu mốc cuối ca |

## C. Lộ trình sau MVP

Năm giai đoạn dự kiến trong **8 tuần** cho nhóm nhỏ. Mỗi giai đoạn có một buổi chơi thử kể cả khi chỉ hoàn thành phần tối thiểu. Nền kỹ thuật theo repo là Windows, Godot 4.7, typed GDScript, ENet/Radmin, online **2–4** người, solo offline và giao diện **en/vi**. Mẫu thử dùng hình khối và tài nguyên đã được phép dùng trong dự án. Giai đoạn 5 dùng Discord cùng tín hiệu dựng sẵn. Voice thu âm chỉ là hạng mục cân nhắc sau lộ trình nếu có kết quả chơi thử và quyết định mở phạm vi. [Kế hoạch MVP](MVP_PLAN.md) · [Quy ước dự án](CONVENTIONS.md)

### Giai đoạn 1 · Một tuần · Đo vòng hiện tại và tạo việc để phối hợp

- **Mục tiêu** là biết đội đang tự phối hợp ở đâu trên vòng 5 phút.
- **Tính năng** gồm hai mốc nhắc rút lui, một vùng bàn giao dễ nhận biết trong sảnh, và nhật ký host cho thời gian đưa món đầu tiên ra xe, số lần bàn giao, chết và bỏ lại. Ghi mốc hét/cười, cứu nhau và lúc có người đợi lâu. Mở đầu bằng buổi thử 3–4 người qua Radmin mà checklist MVP đang để trống.
- **Xong khi** có ba lượt đường cơ sở với 3–4 người và ít nhất một lượt hai người, một lượt solo, cũng như một lượt thử đủ ba cách xe rời. Sau mỗi lượt, đội nêu được quyết định gây đổi tuyến hoặc quyết định bỏ lại. Host và các máy khách đồng ý số đồ, người lên xe và kết quả.
- **Rủi ro mạng** là tín hiệu phát hai lần khi xe đổi pha hoặc camera người chết nhận sự kiện muộn. Gắn tín hiệu vào pha do host chốt và đối chiếu thứ tự sự kiện trên tối thiểu hai instance.

### Giai đoạn 2 · Hai tuần · Hợp đồng ba ca và quầy vật tư

- **Mục tiêu** là tạo một quyết định chi tiêu có ảnh hưởng ngay ca sau.
- **Tính năng** gồm ba ca trong cùng phiên, một sổ chỉ tiêu và một quỹ độc lập, thanh toán ở bãi xe và hai món mua được. Quỹ đầu hợp đồng thử ở mức **30**, vừa đủ mua một đèn công trường hoặc một chèn cửa giá **20** và giữ lại tiền. Giai đoạn này dùng tổng thu cộng dồn làm điều kiện hợp đồng. Mốc thử cho hợp đồng ba ca là **hai lần chỉ tiêu một vòng hiện hành** từ bộ đồ tham chiếu cho quy mô đội. Ví dụ nếu mốc một vòng là 120, thử mục tiêu 240 cho cả ba ca. Chọn bộ tham chiếu trước ca 1 và hiển thị trọn mục tiêu. Mỗi ca có người sống bàn giao được hàng thì ghi thu. Khi cả đội gục, ca đó ghi 0. Qua ca, người chết hồi sinh. Sau ca thứ ba, tổng thu quyết định hợp đồng hoàn thành hay thất bại. Từ kết quả, đội có thể mở hợp đồng mới.
- **Xong khi** chơi trọn ba ca với hai đến bốn người và solo. Hai người cùng mua món cuối chỉ xuất hiện một giao dịch hợp lệ, ví không âm và chi tiền không làm tụt chỉ tiêu đã ghi. Có ít nhất hai cách chi khác nhau trong buổi thử. Kiểm đủ các nhánh hoàn thành, hụt chỉ tiêu, hết giờ, bỏ lại, cả đội chết và client rời giữa lúc giao dịch.
- **Rủi ro mạng** là tải lại scene làm mất sổ hoặc phản hồi cũ nộp thêm tiền. Sổ phiên do host giữ ngoài scene vòng, khóa giao dịch sau khi chốt ca và xác nhận mã ca ở yêu cầu. Nếu rời phòng làm số người online dưới tối thiểu, kết thúc ca theo trạng thái hợp lệ và dừng khởi tạo ca tiếp theo. Tuân thủ đường dọn sạch và chơi lại của `GreyboxLevel.restart_round()`.

### Giai đoạn 3 · Một tuần · Quái thứ hai và tình huống hộ tống

- **Mục tiêu** là tạo một luật buộc cả nhóm đổi cách vận chuyển.
- **Tính năng** gồm Xe đẩy kiểm kê, hai vạch sàn báo trước, một vùng bàn giao đồ nặng và âm/đèn chỉ pha. Xe đẩy đi theo đoạn định sẵn. Một người có thể đặt lại bộ đếm trong khi người kia qua vạch. Bản solo có cửa sổ trì hoãn đủ để người chơi tự chạy qua. Thử luân phiên ma-nơ-canh và xe đẩy trước, sau đó ghép ở hai khu khác nhau để đo xung đột.
- **Xong khi** hai nhóm thử chưa biết luật đều nói lại được quy tắc sau tối đa hai lần gặp. Có ít nhất một pha qua vạch nhờ phối hợp mỗi phiên hai người trở lên. Thử cả cách đặt lại sai thời điểm và hồi phục sau cảnh báo. Solo có thể hoàn thành một chuyến đồ nặng bằng cơ chế trì hoãn.
- **Rủi ro mạng** là hai người kích vạch cùng khung hình hoặc đèn báo khác thời điểm chặn đường. Host đếm lần cắt vạch và quyết định pha. Hai client thử cắt đồng thời, đổi hướng giữa hai vạch và ngắt kết nối ngay lúc giữ nút reset. Kiểm đường rút khi ma-nơ-canh còn hoạt động.

### Giai đoạn 4 · Hai tuần · Biến thể tuyến và sinh map quy mô nhỏ

- **Mục tiêu** là tạo lý do hỏi đường khi người chơi đã thuộc văn phòng.
- **Tính năng** gồm một hành lang cố định và 2–3 cụm phòng dựng tay. Host chọn cụm và một lối phụ, phát danh sách mô-đun có mã ổn định, phiên bản và seed. Thử khóa tùy chọn cho kho thưởng ở bước sau. Giữ map tĩnh làm cấu hình dự phòng khi phép kiểm phát hiện bố cục lỗi.
- **Xong khi** kiểm tự động **100 seed** qua kiểm tra đồ thị và ít nhất **10 bố cục** qua thực địa. Điều kiện gồm mọi điểm đồ bắt buộc có đường đến và về, chìa có đường lấy trước cửa khóa, đồ cồng kềnh lọt qua tuyến rút, quái có đường đi, và luôn có lối tới xe. Ba bố cục chậm nhất được thử ở hai instance và một buổi Radmin. Các máy báo cùng mã bố cục, số món, cửa và kết quả.
- **Rủi ro mạng** là một máy dựng xong muộn, sai thứ tự mã hoặc nhận spawn trước khi scene sẵn sàng. Chỉ khởi động đồng hồ sau khi roster đã được chấp nhận tải xong và xuống xe theo luật dự án. Chốt chính sách trở về sảnh khi hết thời gian chờ. Log seed, bố cục và peer chờ để tái hiện.

### Giai đoạn 5 · Hai tuần · Điều phối bằng bảng ca và tín hiệu ngắn

- **Mục tiêu** là tạo vai trực xe hữu ích trong các đoạn ngắn và kiểm xem liên lạc có mang thêm quyết định chung.
- **Tính năng** gồm bảng trạng thái theo khu, một mạch đèn sảnh điều khiển từ xe và ba tín hiệu dựng sẵn có phụ đề. Cho đổi người trực giữa ca. Chạy thử hai cấu hình **Discord** và **Discord + bảng ca/tín hiệu** với cùng tuyến và cùng điều kiện. Hiện lại hai hoặc ba mốc liên quan trên kết quả ca.
- **Xong khi** ít nhất hai đội thực hiện được việc điều phối cửa hoặc đèn qua tín hiệu ở hai tình huống khác nhau. Đo thời gian một người ở xe, số lần tín hiệu dẫn tới hành động và câu chuyện họ nhớ sau ca. Mất âm thanh vẫn đọc được tín hiệu. Solo dùng nút hẹn giờ tại sảnh cho mạch đèn. Kiểm giao diện hai ngôn ngữ và thử qua Radmin.
- **Rủi ro mạng** là lặp tín hiệu, chọn sai khu sau đổi ca và bảng hiển thị thông tin cũ. Host xác minh khu và pha, giới hạn tần suất ping, gửi thời hạn cùng mã ca. Đo lưu lượng tăng trên mỗi client so với cùng lượt Discord. Mốc thử cho riêng bảng và tín hiệu là trung bình **dưới 2 KB/s mỗi client** trong một phút có thao tác. Nếu kết quả gợi ý voice có giá trị, đánh giá riêng quyền mic trên Windows, tắt tiếng, mất gói, độ trễ, băng thông và khả năng dùng Discord dự phòng.

## D. Bảy ý tưởng quái nguyên bản

**[Suy đoán]** Mỗi ý tưởng có một hành vi quan sát được và một thao tác kết hợp. Dùng hình khối, chuyển động đơn giản, âm hiện có hoặc tạo theo quy ước. Tín hiệu quan trọng có cả hình và tiếng. Chỉ xây Xe đẩy kiểm kê trong lộ trình để đo trước khi chọn ý tưởng tiếp theo. [Quy ước asset, âm thanh và mạng](CONVENTIONS.md)

| Quái | Luật và tín hiệu người chơi đọc được | Khắc chế phối hợp | Hình khối và phương án solo |
| --- | --- | --- | --- |
| **Xe đẩy kiểm kê** · kho hồ sơ | Mỗi lượt người qua cùng một vạch làm sáng một nấc. Đủ **3 nấc**, xe rung rồi chạy hết một đoạn thẳng có kẻ vạch. | Một người đứng ngoài tuyến giữ nút reset, người kia chuyển hàng qua. Đổi lượt ở vùng bàn giao. | Khối hộp, bốn bánh trụ và ba đèn. Solo mở một cửa sổ reset có hẹn giờ. |
| **Tủ giao nhận** · văn phòng | Nhận biết đồ đặt vào một trong hai ô sàn. Khi cả hai ô cùng có hàng, hai tay ngăn kéo trượt ra chặn hành lang. Đèn mặt tủ hiện số ô đang có đồ. | Một người dời kiện khỏi ô đệm, người kia dẫn kiện cồng kềnh qua trước khi ô được lấp lại. | Tủ hộp, hai thanh hộp trượt và hai decal. Solo chuyển từng kiện hoặc dùng ô đệm ngoài vạch. |
| **Dây rút mép vải** · xưởng may | Trong đoạn xưởng, đồ nặng chạm dải vải thì dải quấn món đồ và kéo về cuộn. Dải nổi mép, giật từng nhịp trước khi kéo. | Người khiêng đặt món xuống vùng đệm. Bạn đứng ở đầu cuộn giữ cần nhả trong khi người kia kéo món ra. | Dải hộp dẹt, cuộn hình trụ, một hiệu ứng cuộn. Solo khóa cần nhả trong vài giây. |
| **Vách xếp** · phòng họp | Sau mỗi tiếng chuông, vách xoay một góc cố định. Một dải sáng trên sàn vẽ trước vùng nó sẽ quét. Đứng trong vùng quét bị đẩy vào đường vòng. | Một người đứng ở đầu bên kia gọi nhịp. Người còn lại giữ chốt dừng đúng chu kỳ cho cả nhóm băng qua. | Tấm hộp đứng, bản lề và vệt màu. Solo có chốt hẹn giờ hoặc lối vòng dài. |
| **Máy đóng dấu** · phòng hành chính | Nếu đặt hàng lên bệ khi ô số đỏ, máy đóng dấu món thành hàng tạm giữ, chưa nộp được. Ô số và tiếng gõ báo lúc chuyển trạng thái. | Một người giữ cần gạt để đổi ô sang xanh, người kia kéo hàng ra trước khi nó khóa lại. | Hộp, trụ dập và hai trạng thái màu kèm ký hiệu. Solo giữ cần đủ lâu để tạo cửa sổ lấy món. |
| **Cột thu bóng** · hành lang | Lau vệt bóng khi hai dải sáng từ hai hướng cùng cắt mặt cột. Nếu thiếu một hướng sáng, bóng bò dọc một mép sàn về điểm đệm, làm tắt đèn khu đó. Thân cột có hai mắt đèn báo từng hướng. | Một người đặt đèn công trường. Người còn lại chiếu từ hướng thứ hai rồi đổi vị trí khi xe hàng qua. | Trụ, hai mắt đèn và một dải bóng. Solo tận dụng đèn trần cố định làm nguồn sáng thứ nhất. |
| **Dãy móc trượt** · kho treo | Chạy dọc đường ray trên đầu, dừng ở móc đang chịu tải lâu nhất. Tiếng xích và ký hiệu dưới móc báo trước tuyến quét. | Một người treo vật nhẹ làm mồi ở đầu ray. Bạn theo dấu trên sàn để vượt quãng trống có thời hạn. | Ray hộp, móc ghép từ thanh hộp và một điểm móc tương tác. Solo gài mồi trước rồi chọn đường vòng nếu trễ nhịp. |

## E. Câu hỏi còn mở và mâu thuẫn giữa nguồn

| Điểm cần chốt | Bằng chứng hiện có | Cách kiểm hoặc hệ quả |
| --- | --- | --- |
| **Tên và phạm vi V81** | Thông báo chính thức tên V80. Steam ghi build public mới hơn ngày 17/04. Tên V81 được nhận diện qua cộng đồng. Có bài chép ghi chú V81 ngày 03/04 từ thời thử nghiệm, trước mốc public. [Thông báo V80](https://steamcommunity.com/app/1966720/announcements/) · [Steam public](https://steamdb.info/app/1966720/depots/) · [Bản chép nhánh thử](https://steamcommunity.com/app/1966720/discussions/0/802343728582946328/) | Đối chiếu số hiện trong game và ghi lại mã build trước khi gắn một thay đổi riêng với bản công khai tháng 4. |
| **Đường cong tăng chỉ tiêu** | Wiki gần V80 dùng `200` và `4`. Các nguồn mod hoặc hướng dẫn cũ có công thức dùng `100` và `16`. Một mod tương thích V81 ghi mức cơ sở vanilla là `200`. Điểm của đường cong `C`, bước làm tròn và dữ liệu may mắn từ ca nào vẫn cần tái kiểm. [Profit Quota](https://lethal-company.fandom.com/wiki/Profit_Quota) · [Mô tả công thức mod cũ](https://thunderstore.io/c/lethal-company/p/seechela/Configurable_Quota/v/1.6.0/) · [Mã cấu hình mod đối chiếu vanilla](https://old.thunderstore.io/c/lethal-company/p/LuciusofLegend/QuotaOverhaul/source/) | Ghi ít nhất năm lần tăng trên cùng build với seed và nội thất kiểm soát. Dùng các mốc `130 → 380 → 780` chỉ để hiểu hình dạng tăng. |
| **Thưởng bán sớm và làm tròn tỷ giá** | Guide cộng đồng hiển thị `+45/+30/+15/0` theo ngày. Bài công thức dùng tham số nội bộ `2/1/0/−1`, tương ứng `+30/+15/0/−15` trước khi chặn về 0. Có báo cáo cũ trừ đúng 15 tại ngày `0`. [Guide: Contract](https://lethal-company.fandom.com/wiki/Guide%3AContract) · [Profit Quota](https://lethal-company.fandom.com/wiki/Profit_Quota) · [Tái hiện ngày 0 của người chơi](https://www.reddit.com/r/lethalcompany/comments/18hu8o5) | Dùng bốn lượt save giống nhau để bán cùng một rổ hàng ở bốn ngày, ghi tiền hiện trên terminal, tiền thực nhận và thưởng riêng. |
| **Giá dụng cụ và thời gian hồi dịch chuyển** | Trang tiếng Anh gần V80 ghi bộ đàm **10** và đèn tốt **28**. Hướng dẫn cũ tiếng Ý ghi **12** và **25**. Trang riêng thiết bị chiều vào ghi **210 giây**. Bài tàu và cửa hàng ghi khoảng **5 phút**. [Store](https://lethal-company.fandom.com/wiki/Store) · [Bảng giá tiếng Ý](https://lethal-company.fandom.com/it/wiki/Negozio) · [Inverse Teleporter](https://lethal-company.fandom.com/wiki/Inverse_teleporter) · [The Ship](https://lethal-company.fandom.com/wiki/The_Ship) | Đọc giá gốc trong terminal của build chuẩn. Đo thời gian từ lúc kích hoạt đến lúc nút dùng lại được và ghi riêng ảnh hưởng của utility slot lên đồ bị rơi. |
| **Số đồ, xác suất và khác biệt theo đội** | Bảng đồ thường, biến thể nội thất, đồ sự kiện và tổng thu có phạm vi khác nhau. Bảng power theo khu và công thức chỉ tiêu không đưa số người làm đầu vào. V80 sửa cách làm tròn spawn so với bài thuật toán V45. Quy mô các ngoại lệ solo cụ thể trên V81 còn chưa rõ. [Bảng khu](https://lethal-company.fandom.com/wiki/Moons) · [Bài cơ chế V45](https://lethal-company.fandom.com/wiki/Mechanics) · [Thay đổi V80](https://steamcommunity.com/app/1966720/announcements/) | So lượt 1/2/4 người trên cùng seed, cùng khu và thời tiết. Ghi riêng đồ thường, đồ đặc biệt, số lần sinh và hành vi thay đổi khi chỉ còn một người. |
| **Đường đi và quyền sở hữu trên V81** | DunGen có tuyến chính và quy tắc khóa. Một số vị trí dịch chuyển có thể làm người chơi kẹt. Mã mod cho thấy ví dụ đổi chủ AI và RPC khi tải map. Chưa có ma trận quyền cho mọi quái và vật phẩm, hay đảm bảo đồ có thể vận chuyển qua mọi cửa. [DunGen](https://dungen-docs.aegongames.com/latest/core-concepts/dungeon-flow/) · [Ví dụ quyền AI](https://lethal.wiki/dev/apis/lethallib/custom-enemies/coding-ai) · [Phân tích tải map](https://github.com/mariusvn/LC-DungeonLoadingOptimizer) | Với dự án mình, thu log từ host và client theo mã ca để kiểm trạng thái động. Thử cửa, chỗ kẹt, thời hạn rút và mất kết nối ở cả phương án tĩnh lẫn ghép cụm. |
| **Voice trong phòng kín và mức đóng góp vào độ vui** | Bộ đàm và giao tiếp theo khoảng cách có tài liệu mô tả. Ngưỡng tắt tiếng, suy hao qua cửa và mức chênh giữa người nói, người nghe và AI nghe tiếng trong build public chưa được đo ở đây. Báo cáo người chơi và số lượt xem cũng chưa xác định mức đóng góp riêng của voice vào sức lan truyền. [Walkie-Talkie](https://lethal-company.fandom.com/wiki/Walkie-Talkie) · [Bảng âm thanh AI](https://lethal-company.fandom.com/wiki/Audible_Sounds) · [Phỏng vấn Zeekerss](https://www.pushtotalk.gg/p/how-lethal-company-sold-10-million-copies) | So Discord với Discord có bảng và tín hiệu trước. Nếu tín hiệu hữu ích nhưng thiếu cảm giác khoảng cách, đo ở cùng hành lang, sau cửa đóng và ở hai khu khác nhau trước khi lập phạm vi voice. |
| **Hợp đồng Ca Trực Đêm nên ghi nhớ tới đâu** | Kế hoạch cũ mô tả hai tầng, mã đang có một tầng. Buổi 3–4 người qua Radmin chưa được đánh dấu trong checklist. Mốc 3 ca, giá vật tư, ước lượng ngày công và tiêu chí thử là giả thuyết. [MVP_PLAN](MVP_PLAN.md) · [Map trong mã](../levels/greybox_01/greybox_01.gd) | Dùng map một tầng làm đường cơ sở. Sau giai đoạn 2, hỏi đội có thực sự muốn tiếp tục ca sau và họ có cần lưu qua lần tắt host. Sổ trong phiên đủ cho đợt thử lần đầu. |
