# Credits

Asset bên thứ ba dùng trong game. Mỗi dòng: tên — tác giả — link — giấy phép.

- RPG Audio — Kenney Vleugels (Kenney.nl) — https://kenney.nl/assets/rpg-audio — CC0 1.0. Dùng 23 file (bước chân, cửa, vải, thả đồ, tiếng cọt kẹt) trong `assets/audio/kenney_rpg_audio/`, kèm `License.txt` gốc.
- Universal Base Characters (bản Standard miễn phí) — Quaternius — https://quaternius.com/packs/universalbasecharacters.html — CC0 1.0. Dùng `Superhero_Male_FullBody` làm ma-nơ-canh, đã gỡ tham chiếu texture trong file glTF; nằm ở `assets/models/quaternius_ubc/` kèm `License.txt` gốc.
- Texture Plaster007, Tiles140, OfficeCeiling001, Asphalt031 (1K JPG) — ambientCG — https://ambientcg.com — CC0 1.0. Nằm ở `assets/textures/ambientcg/`.
- "Old Door" — Game Ready Art (https://sketchfab.com/jesperbj) — https://sketchfab.com/3d-models/old-door-f2f77bd326c9486eaee65b87e84e9be9 — **CC BY 4.0** (bắt buộc ghi tên). **Đã chỉnh sửa:** tách khung và cánh cửa, xoay cánh về vị trí đóng, đổi tỉ lệ (`features/doors/door_model.gd`). Nằm ở `assets/models/old_door/`.
- "Lotta tra Como" — Francesco Coldesina (https://sketchfab.com/topfrank2013) — https://sketchfab.com/3d-models/lotta-tra-como-2554c38364d0432dba69bf721fb14e5e — **CC BY 4.0** (bắt buộc ghi tên). Dùng nguyên bản, chỉ đổi tỉ lệ. Nằm ở `assets/models/lotta_tra_como/`.
- "Alien Creature" — LaudoStudio (https://sketchfab.com/LaudoStudio) — https://sketchfab.com/3d-models/alien-creature-9496ea371d27428588fd6f481ce6df7e — **CC BY 4.0** (bắt buộc ghi tên; tác giả gắn nhãn NoAI: không dùng làm dữ liệu cho AI tạo sinh). **Đã chỉnh sửa:** đổi tỉ lệ, phủ màu da tối hơn, thêm mắt phát sáng, tạo dáng đi/chạy bằng code (`features/monster/listener_body.gd`). Dùng làm Kẻ Nghe Sàn. Nằm ở `assets/models/alien_creature/`.
- Furniture Kit — Kenney (Kenney.nl) — https://kenney.nl/assets/furniture-kit — CC0 1.0. Dùng cho nội thất (màu được làm xám, tối khi chạy game) và cho 7 loại đồ nhặt. Nằm ở `assets/models/kenney_furniture/`.
- Car Kit (garbage-truck, sedan, sedan-sports, suv, van, hatchback-sports, delivery, cone, box, debris-tire, debris-door, wheel-default) — Kenney (Kenney.nl) — https://kenney.nl/assets/car-kit — CC0 1.0. Nằm ở `assets/models/kenney_car_kit/`.
- Factory Kit 3.0 (box-small, box-wide, box-large, box-long, scanner-low, conveyor-bars-stripe-high, screen-panel-small, machine-bed, machine-window, cog-b, pipe-large-valve) — Kenney — https://opengameart.org/content/factory-kit — CC0 1.0. GLB, colormap và giấy phép gốc nằm ở `assets/models/kenney_factory_kit/`.
- Sewing machine — Poly by Google — https://poly.pizza/m/dwLFqHHYBxB — CC BY 3.0 (https://creativecommons.org/licenses/by/3.0/). Đặt lên bàn Godot, căn kích thước và giảm bão hòa vật liệu khi chạy game. Tệp GLB nằm ở `assets/models/poly_google_sewing/`.
- Godot Engine 4.7 — Godot Engine contributors, Juan Linietsky, Ariel Manzur — https://godotengine.org — MIT. Thông báo giấy phép đầy đủ (kèm thư viện bên thứ ba trong engine) được ghi ra `build/LICENSES.txt` mỗi lần export và phải đi kèm bản build.

Tường, sàn, trần vẫn là khối hình học của Godot, chỉ phủ texture ambientCG. CREDITS.md được chép vào bản build (`CREDITS.txt`) để ghi tên các tác giả CC BY. Các âm thanh còn lại (xe, còi, bíp, nhạc khi chết, tiếng nền, nhạc truy đuổi của ma-nơ-canh) được tạo bằng code (`core/sfx.gd`); font là font mặc định của Godot.
