# Quy ước dự án — áp dụng cho MỌI AI agent và người viết code

Tên tạm của game: **Night Shift / Ca Trực Đêm** — game kinh dị co-op 3D, 2–4 người, PC Windows.
Kế hoạch MVP: xem `docs/MVP_PLAN.md`.

Đọc hết file này trước khi viết code. Nếu yêu cầu của người dùng mâu thuẫn với file này, hỏi lại người dùng.

---

## 1. Công nghệ (không tự ý đổi)

| Hạng mục | Giá trị |
|---|---|
| Engine | **Godot 4.7 stable**, bản thường (KHÔNG phải bản .NET) |
| Đường dẫn Godot | `D:\GoDot\Godot_v4.7-stable_win64.exe\Godot_v4.7-stable_win64_console.exe` (lệnh `godot` cũng trỏ tới bản này) |
| Ngôn ngữ | **Typed GDScript** duy nhất. Không C#, không GDExtension tự viết |
| Renderer | Forward+ |
| Mạng | High-level multiplayer của Godot, `ENetMultiplayerPeer`, cổng UDP mặc định `7777` |
| Chơi qua Internet (MVP) | Radmin VPN: host đưa IP 26.x.x.x, client nhập IP. Không có Steam trong MVP |
| Voice (MVP) | Discord, ngoài game. Chưa làm voice trong game |

### Cấm dùng API/cú pháp Godot 3
Đây là lỗi AI hay mắc nhất. Không dùng:

| Sai (Godot 3) | Đúng (Godot 4) |
|---|---|
| `KinematicBody`, `Spatial` | `CharacterBody3D`, `Node3D` |
| `move_and_slide(velocity, Vector3.UP)` | gán `velocity` rồi gọi `move_and_slide()` |
| `yield(...)` | `await ...` |
| `export var`, `onready var` | `@export var`, `@onready var` |
| `connect("signal", self, "_method")` | `signal_name.connect(_method)` |
| `remote`, `master`, `puppet`, `rset` | `@rpc(...)`, `MultiplayerSynchronizer` |
| `get_tree().network_peer` | `multiplayer.multiplayer_peer` |
| `instance()` | `instantiate()` |
| `PoolStringArray`, `deg2rad` | `PackedStringArray`, `deg_to_rad` |

Nếu không chắc một API có trong 4.7, tra tài liệu `https://docs.godotengine.org/en/stable/` thay vì đoán.

---

## 2. Cấu trúc thư mục

Gom theo tính năng: scene `.tscn` và script `.gd` của cùng một thứ nằm chung thư mục.

```
res://
  core/            Autoload và hằng số dùng toàn game (Settings, GameConfig, Net...)
  features/
    interaction/   Interactable: thành phần gắn vào thứ người chơi bấm E được
    player/        player.tscn, player.gd, flashlight...
    items/         đồ nhặt được
    doors/
    monster/
    round/         đồng hồ, chỉ tiêu, xe, kết quả vòng
    props/         đồ trang trí đứng yên (PropFactory), dữ liệu đặt đồ nằm ở từng level
  levels/
    shift_sites.gd danh mục địa điểm (mã màn, scene, bố cục, mã kiểm tra)
    greybox_01/    Văn phòng: map khối hộp, bố cục đổi theo ca (office_layout.gd)
    warehouse/     Kho trung chuyển
    sewing_mill/   Xưởng may
    pump_station/  Trạm bơm
    scrap_yard/    Trạm phân loại phế liệu
    substation/    Trạm biến áp
    cold_storage/  Kho lạnh
  ui/
    main_menu/
    hud/
    settings/
  i18n/            translations.csv + font
  assets/          asset bên thứ ba (models, audio, fonts) — phải có trong CREDITS.md
  tests/           scene kiểm tra tự động chạy headless
  docs/
```

Không tạo thư mục gốc mới ngoài danh sách trên khi chưa hỏi người dùng.

---

## 3. Viết GDScript

Theo GDScript style guide chính thức. Các điểm bắt buộc:

- **Mọi biến, tham số, giá trị trả về đều có kiểu.** `var speed: float = 5.0`, `func get_items() -> Array[Item]:`. Dùng `:=` khi kiểu đã rõ từ vế phải.
- Project bật cảnh báo kiểu ở mức **error** (`untyped_declaration`, `unsafe_*`). Không tắt cảnh báo để code chạy được.
- Tên:
  - file và thư mục: `snake_case` (`player_controller.gd`)
  - `class_name`: `PascalCase`
  - node trong scene: `PascalCase`
  - hàm và biến: `snake_case`; hàm/biến nội bộ bắt đầu bằng `_`
  - hằng số và enum value: `UPPER_SNAKE_CASE`
  - signal: thì quá khứ (`item_picked_up`, `round_ended`)
- Thứ tự trong file: `class_name` → `extends` → signals → enums → constants → `@export` → biến → `@onready` → `_ready`/`_process`... → hàm public → hàm `_private`.
- Lấy node bằng `@onready var x: Node3D = $Path` hoặc `%UniqueName`. Không `get_node()` rải rác trong `_process`.
- Logic vật lý và chuyển động trong `_physics_process`, không trong `_process`.
- Ưu tiên signal để báo lên trên; gọi hàm để ra lệnh xuống dưới. Con không biết cha là ai.
- Số "ma thuật" (tốc độ, thời gian, khoảng cách) đặt thành `@export` hoặc hằng số có tên.
- Comment bằng tiếng Anh, ngắn, giải thích **vì sao**, không nhắc lại code làm gì.
- Hàm dài quá ~40 dòng thì tách.

---

## 4. Multiplayer — quy tắc quan trọng nhất

**Host (peer id `1`) là nguồn sự thật duy nhất.** Host cũng là một người chơi (listen server).

| Host quyết định | Client tự quyết |
|---|---|
| Nhặt/thả/vị trí đồ vật | Chuyển động và hướng nhìn của chính mình |
| Cửa, điện, đèn | Bật/tắt đèn pin và ngồi (đồng bộ qua `MultiplayerSynchronizer` của người chơi) |
| Máu, cái chết | Camera, UI, âm thanh cục bộ |
| Quái: AI, vị trí, ai đang nhìn nó | |
| Đồng hồ, chỉ tiêu, kết quả vòng | |

Mẫu bắt buộc:

1. Client **yêu cầu**: `@rpc("any_peer", "call_local", "reliable")` gửi tới host bằng `rpc_id(1, ...)`.
2. Host **kiểm tra** (`multiplayer.is_server()`), dùng `multiplayer.get_remote_sender_id()` để biết ai gửi, từ chối nếu không hợp lệ (quá xa, đồ đã có người cầm, người đã chết...).
3. Host **phát kết quả**: `@rpc("authority", "call_local", "reliable")` tới mọi người.

### Số người chơi (luật cứng cho chế độ online)
- **Tối thiểu 2, tối đa 4**, tính cả host. Dùng `GameConfig.MIN_PLAYERS` / `GameConfig.MAX_PLAYERS` trong `core/game_config.gd`; không viết số 2 hay 4 ở chỗ khác.
- Tạo server với `max_clients = GameConfig.MAX_PLAYERS` (dư 1 chỗ so với số client thật): người thừa vẫn kết nối được để host gửi lý do `ERR_ROOM_FULL` rồi ngắt sau `Net.KICK_DELAY_SEC`. Nếu để ENet tự từ chối, người thừa chỉ thấy kết nối bị treo đến khi hết thời gian chờ. Việc nhận/từ chối nằm trong `core/net.gd` (`_admission_problem`).
- Host chỉ bắt đầu vòng chơi online khi số người >= `MIN_PLAYERS`. Không thêm cờ hay ngoại lệ nào bỏ qua luật này cho chế độ online.
- **Chế độ chơi một mình** là chế độ riêng, hoàn toàn offline: `Net.start_solo()` (nút "Chơi một mình" ở menu). Không mở cổng mạng, không có phòng chờ, không dùng để lách luật 2–4 người. Chỉnh độ khó riêng bằng các hằng `GameConfig.SOLO_*`. Chỉ ở chế độ này, Esc mới tạm dừng cả thế giới (`get_tree().paused`).

Thêm:
- Node người chơi tên là chính peer id (`str(peer_id)`), authority của node đó (chỉ phần chuyển động) là peer id đó.
- Spawn người chơi và đồ vật bằng `MultiplayerSpawner`. Đồng bộ vị trí liên tục bằng `MultiplayerSynchronizer`, không tự gửi RPC mỗi frame.
- Đồ vật: chỉ host chạy vật lý; client giữ đồ ở trạng thái `freeze` và chép `synced_transform`. Khi có người cầm, mỗi máy tự cho món đồ bám theo tay người đó (không đồng bộ vị trí lúc đang cầm).
- Vòng chơi (`features/round/round_manager.gd`): host quyết định bắt đầu, tiền đã thu, kết thúc; client chỉ tự đếm giờ giữa các tin nhắn. Luật vòng (thời gian, tỉ lệ chỉ tiêu) nằm trong `GameConfig`.
- Xe đến và rời đi: host quyết định phase, ghế, tài xế và việc rời bãi; client gửi yêu cầu lên/xuống hoặc bắt đầu/nhả giữ G. Host kiểm tra và phát sự kiện tin cậy, từng máy tự chạy đường xe cố định; không gửi vị trí xe mỗi frame. Chỉ bắt đầu đồng hồ và thời gian ngủ của quái khi mọi người đã xuống xe.
- Chơi lại / sang ca sau: dùng `GreyboxLevel.restart_round()` (chỉ khi vòng đã `ENDED`; khóa ca bằng `Net.lock_next_shift()` → dừng đồng bộ người chơi → xóa người chơi/đồ → mới tải màn tiếp). Không gọi thẳng `Net.restart_match()`, vì sẽ sinh lỗi "Node not found" ở client.
- Đổi màn: host chọn địa điểm theo ca (`ShiftSites.for_shift()`), rồi gửi trong `_begin_game` lần tải (`layout_revision`), `ShiftSites.VERSION`, mã màn, seed, mô-đun bố cục và mã kiểm tra (`ShiftSites.fingerprint()`). Mỗi máy tự dựng bố cục, so mã kiểm tra rồi mới báo `report_level_loaded()`. Sai mã → `ERR_LAYOUT_MISMATCH`; quá `GameConfig.LEVEL_LOAD_TIMEOUT_SEC` → `ERR_LAYOUT_LOAD_TIMEOUT`. Màn mới phải đăng ký trong `levels/shift_sites.gd` và tăng `ShiftSites.VERSION` khi đổi bố cục.
- Hợp đồng ba ca (`Net.contract`, lớp `ShiftContract`): chỉ host sửa (chỉ tiêu, quỹ, vật tư đã đặt/đã giao), rồi gửi bản sao qua `_sync_contract`. Giá và luật vật tư lấy từ `GameConfig`. Mọi yêu cầu trong ca (vật tư, điều phối, búa, bơm, xe đẩy) gửi kèm mã hợp đồng, số ca và lần tải; host bỏ yêu cầu cũ bằng `_shift_action_is_current()` và kiểm tra `_loading_level`.
- Trạm khảo sát (`ShiftSurvey`, vị trí từ `SurveyLayout.find()`): vị trí trạm tính từ bố cục, đồ trang trí và vùng cấm của màn (`_get_survey_blocked()`), nên mọi máy dựng giống nhau mà không cần RPC. Client gửi `Net.request_survey()`; host kiểm tra khoảng cách, người còn sống, vòng đang chạy và `GameConfig.SURVEY_REPORT_INTERVAL_SEC`, rồi phát `publish_survey_report()` kèm mã hợp đồng, số ca và lần tải. Sơ đồ trên xe chỉ hiển thị, dựng lại từ đầu mỗi ca.
- Phiếu ca cuối và biến thể: sau khi ca trước ca cuối được chốt, host tung trước một seed cho mỗi địa điểm trong `ShiftSites.FINAL_SITES` (`Net.site_offer`) và gửi qua `_sync_site_offer`. Chỉ host chọn (`Net.choose_final_site()`; yêu cầu từ client bị bỏ). Biến thể = `ShiftSites.variant_for(site, seed)` và được gửi như danh sách mô-đun (`variant_modules`), nên nằm trong hàng bố cục và mã kiểm tra. Màn đọc biến thể bằng `get_variant()`. Biến thể 0 luôn là bố cục gốc; đổi bố cục biến thể thì tăng `ShiftSites.VERSION`.
- Kẻ Nghe Sàn (`FloorListener`, Trạm phế liệu): chỉ host nghe tiếng, từ vị trí người chơi đã đồng bộ (không có RPC tiếng bước chân). Vùng sàn thép khai báo trong `ScrapYardLevel.METAL_ZONES`; thông số nghe nằm trong `GameConfig.LISTENER_*`. Màn ca cuối chỉ được chọn trong `ShiftSites.FINAL_SITES`.
- Thiêu Thân (`LampMoth`, Trạm biến áp): chỉ host chọn mục tiêu, từ trạng thái đèn pin đã đồng bộ của người chơi (`is_flashlight_on()`) và vị trí đèn công trường (`ShiftSupplies.work_light_position()`), không thêm RPC. Thông số nằm trong `GameConfig.MOTH_*`. Đèn gần quái nhấp nháy qua `LightFlicker.restless` (tính từ vị trí và trạng thái đã đồng bộ, không dùng `randf()`).
- Kẻ Treo Móc (`RailHanger`, Kho lạnh): chỉ đi theo ray móc của màn (`ColdStorageLevel.get_rail_points()` / `get_rail_links()`, tính từ biến thể nên mọi máy dựng giống nhau). Chỉ host chọn mục tiêu, từ vị trí và trạng thái ngồi (`crouching`) đã đồng bộ của người chơi, không thêm RPC. Thông số nằm trong `GameConfig.HANGER_*`.
- Sổ tay (`Profile`, autoload, `core/profile.gd`): hồ sơ riêng của từng người, lưu ở `user://profile.json` có số `DATA_VERSION`. File không đọc được thì đổi tên thành `.broken-<thời gian>` rồi tạo sổ mới, không xóa. Mỗi máy tự ghi từ dữ liệu đã đồng bộ qua `ShiftRecorder` (không thêm RPC). Kết quả hợp đồng do host quyết định; mỗi hợp đồng chỉ được ghi một lần (khóa theo phiên). Khi chạy scene trong `res://tests/`, `Profile` chỉ giữ trong bộ nhớ, không chạm file thật. Dấu tay áo gửi bằng `_request_mark` sau `_request_register` (để bản cũ vẫn nhận `ERR_VERSION_MISMATCH`). Hợp đồng khó: host chọn, luật trong `GameConfig.HARD_CONTRACT_*`. Quái mới phải vào nhóm `Profile.THREAT_GROUP` và có mục trong `Profile.Threat` / `ShiftRecorder.entry_for()`.
- Diễn tập (practice): một ca ở địa điểm host chọn, đủ mỗi loại vật tư một món, chơi lại cùng seed. Diễn tập online vẫn theo luật 2–4 người; diễn tập offline đi qua `Net.start_solo()`.
- File số liệu chơi thử (`user://dispatch-playtest.jsonl`, `user://pump-playtest/`) chỉ được ghi khi `GameConfig.records_playtest_metrics()` đúng: bản debug, hoặc bản phát hành chạy với `-- --playtest-metrics`. Bản build gửi bạn bè không tự ghi file.
- Khoảng cách tối đa host chấp nhận yêu cầu mở cửa/nhặt đồ: `GameConfig.INTERACT_MAX_DISTANCE`. Tìm node người chơi theo peer id bằng `Player.find_by_peer()`.
- Lớp vật lý (`GameConfig.LAYER_*`, tên trong `project.godot`): 1 `world`, 2 `doors`, 3 `items`. Người chơi, đồ vật và tia tương tác va chạm cả 3 lớp; ma-nơ-canh chỉ va chạm `world` (nó tự mở cửa khi đến gần và đi xuyên qua đồ). Mọi thứ mới phải chọn lớp rõ ràng.
- Cái chết do host quyết định: `GreyboxLevel.kill_player(peer_id)`. Người chết chuyển sang chế độ xem (`Spectator`); cả đội chết thì vòng kết thúc.
- Ma-nơ-canh: số con (`GameConfig.mannequin_count()`) và giờ thức (`GameConfig.mannequin_wake_delay()`) chỉ khai báo trong `GameConfig`. Host chọn vị trí và con ở phòng trưng bày được tráo với con giả nào, rồi spawn bằng `MultiplayerSpawner` với `spawn_function` (dữ liệu spawn là `Dictionary`), để mọi máy dựng y hệt và tự dời con giả, không cần RPC riêng.
- Phiên bản: host từ chối client khác `GameConfig.GAME_VERSION` (`ERR_VERSION_MISMATCH`). **Tăng `GAME_VERSION` mỗi lần gửi bản build mới cho bạn bè.**
- Tin nhắn phòng chờ (`_sync_roster`, `_begin_game`) chỉ gửi tới người đã đăng ký trong `Net.players`, không dùng `.rpc()` cho mọi peer: người bị từ chối vẫn còn kết nối đến khi host ngắt. Người bị từ chối chờ host ngắt (host ngắt qua `SceneMultiplayer.disconnect_peer`), không tự đóng kết nối.
- Hiệu ứng không khí phải giống nhau trên mọi máy nhưng không tốn băng thông: tính từ dữ liệu đã đồng bộ (thời gian vòng, vị trí quái), không dùng `randf()`. Ví dụ: `levels/light_flicker.gd`.
- Làm mượt hình ảnh (`Player._smooth_view()`): vị trí người chơi và ma-nơ-canh gửi 30 lần/giây; phần bù chỉ dời đầu, thân và bảng tên được vẽ, không bao giờ đổi `global_position` mà host dùng để kiểm tra.
- Dữ liệu tần suất cao (vị trí) dùng `unreliable` / `unreliable_ordered`. Sự kiện (nhặt đồ, chết, kết thúc vòng) dùng `reliable`.
- Không gửi `Object`/`Node` qua RPC; gửi id, `NodePath` hoặc giá trị đơn giản.
- Code chỉ host được chạy phải có guard `if not multiplayer.is_server(): return` ở đầu.
- Mọi tính năng mạng phải thử với **ít nhất 2 instance** (Debug → Customize Run Instances) trước khi báo xong.

---

## 5. Đa ngôn ngữ (English + Tiếng Việt)

- **Ngôn ngữ mặc định: tiếng Anh (`en`)**, kể cả khi Windows đang để tiếng Việt. Người chơi đổi sang `vi` trong Settings. Fallback: `en`.
- **Không bao giờ viết chữ người chơi nhìn thấy trực tiếp** vào code hay scene. Dùng khóa dịch:
  - trong scene: đặt `text` của Label/Button là khóa (ví dụ `UI_HOST`), Godot tự dịch.
  - trong code: `tr("UI_HOST")`.
- Khóa viết `UPPER_SNAKE_CASE` có tiền tố: `UI_` (menu), `HUD_`, `ITEM_`, `ROUND_`, `MSG_` (thông báo), `SET_` (settings), `ERR_`, `WORLD_` (chữ trong thế giới game, ví dụ biển hiệu `Label3D`).
- Tất cả bản dịch nằm trong **một file** `res://i18n/translations.csv`, cột: `keys,en,vi`. Mỗi khóa mới phải có đủ cả `en` và `vi` trong cùng thay đổi.
- Chuỗi có biến dùng placeholder có tên, không nối chuỗi:
  `tr("HUD_QUOTA").format({"current": 120, "target": 300})` với bản dịch `Quota: {current}/{target}`.
- Ngôn ngữ đã chọn lưu trong `user://settings.cfg`.
- Font dùng chung phải hiển thị đủ dấu tiếng Việt; đặt trong `res://i18n/` và ghi vào `CREDITS.md`.
- Không dịch: tên người chơi, địa chỉ IP, tên file.
- Menu, Cài đặt và Sổ tay dùng chung `ui/menu_theme.tres`; đổi màu, nút, cỡ chữ ở đó, không ghi đè từng node.
- UI phải chịu được chữ tiếng Việt dài hơn tiếng Anh ~30% (dùng container, không đặt kích thước cứng cho Label).

---

## 6. Asset và giấy phép

- Chỉ dùng asset có giấy phép đã kiểm tra (ưu tiên CC0). "Miễn phí" không có nghĩa là được dùng.
- Mỗi asset bên thứ ba phải có một dòng trong `CREDITS.md`: tên, tác giả, link, giấy phép.
- Không tự tải hay thêm asset, addon, plugin. Đề xuất cho người dùng trước.
- MVP dùng hình khối (CSG / MeshInstance3D primitive). Không cần Blender.
- Kênh âm thanh (`core/audio_buses.tres`): `World` có tiếng vang, `Muffled` là tiếng bị tường hoặc cửa đóng chắn. `Acoustics` (`levels/acoustics.gd`) tự gán kênh cho mọi `AudioStreamPlayer3D`; tính riêng trên từng máy, không RPC. Màn có loại sàn riêng thì viết đè `_step_sound_at()`.
- Đo tốc độ khung hình và chụp ảnh từng địa điểm (mở cửa sổ thật): `godot --path . res://tests/site_benchmark.tscn -- --output-dir=<thư mục> --site=<mã màn>`.
- Bề ngoài từng địa điểm khai báo ở một chỗ: `SiteStyle.for_site()` (`levels/site_style.gd`: tường, sàn, trần, màu đèn, ống, cột, cửa, vết bẩn). `SiteDressing` dựng ống, cột, dầm và vết bẩn từ đó: không va chạm, chọn vị trí theo ô (không `randf()`), không RPC. Máy móc trong `FactoryProps`; ảnh bề mặt lấy qua `IndustrialGraphics.surface()`; nhiều khối nhỏ thì gộp bằng `IndustrialGraphics.merge()`. Mỗi ảnh tường ứng với đúng một tầng cao 3 m.
- Đồng đội (`WorkerBody`) cũng dùng `FleshFigure` với `workwear` (vải phủ che cơ bắp, găng, ủng, dải phản quang vẽ trong shader). Đồ nhặt được làm cũ trong `LootGlow` (`PropFactory.weather()`).
- Thân quái dạng người dùng chung `FleshFigure` (`features/monster/flesh_figure.gd`): lấy cơ thể Quaternius (CC0), làm gầy, kéo dài, phủ da/mặt trong `assets/textures/generated/`, tạo dáng bằng code trong `update_pose()`; `swelling`/`hump`/`blood` cho con to gù, đẫm máu (Kẻ Nghe Sàn), vệt máu trên sàn là `BloodTrail`. Chỉ là hình ảnh trên từng máy, không RPC. Không ghi vào `_rig.rotation.z` (`ThreatHealth` dùng để giật mình/gục).
- Mưa ngoài bãi: `Rain` (`levels/rain.gd`), chỉ là hình ảnh, chuyển động trong shader; bầu trời dùng chung `levels/night_sky.tres`.
- Chụp cận cảnh đồ trong màn: `godot --path . res://tests/industrial_asset_capture.tscn -- --out=<thư mục> --props`.
- Mọi âm thanh đi qua `core/sfx.gd`: âm thu sẵn (Kenney RPG Audio, CC0, trong `assets/audio/`) hoặc tạo bằng code. Muốn thêm/thay âm thanh: đề xuất asset cho người dùng trước, ghi vào `CREDITS.md`, rồi cho hàm tương ứng trong `Sfx` trả về stream đã load.

---

## 7. Cách AI làm việc trong repo này

- **Không cài, tải, nâng cấp phần mềm, addon, plugin hay package** khi chưa được người dùng đồng ý rõ ràng.
- Không sửa PATH, registry, firewall hay thiết lập hệ thống.
- Không sửa file bằng `Get-Content`/`Set-Content` của Windows PowerShell 5.1: nó đọc sai UTF-8 (hỏng chữ tiếng Việt) và thêm BOM. Dùng công cụ sửa file của agent hoặc Git Bash.
- **Không commit, không push** trừ khi người dùng yêu cầu. Khi được yêu cầu: tác giả là người dùng (`hieutrungg`), **không thêm dòng `Co-Authored-By` hay ghi công AI** vào commit/PR.
- Mỗi task một nhánh Git (`feat/...`, `fix/...`). Hai agent không sửa cùng một file cùng lúc.
- Chỉ sửa file liên quan đến task. Muốn đổi `project.godot`, file quy ước này hoặc kiến trúc mạng thì nói rõ trong báo cáo.
- Thay đổi nhỏ, mỗi lần một bước chạy thử được.
- Kiểm tra trước khi báo xong:
  1. Import và tìm lỗi script:
     `godot --headless --path . --import`
  2. Kiểm tra cú pháp một script:
     `godot --headless --path . --check-only --script res://duong/dan/file.gd`
  3. Chạy các scene kiểm tra trong `tests/` (in `PASS`/`FAIL`, thoát với mã 0 nếu đạt):
     `godot --headless --path . res://tests/smoke_day1.tscn`
     Thay đổi về menu, vòng chơi hay chế độ một mình thì chạy thêm:
     `godot --headless --path . res://tests/solo_smoke.tscn`
     Thay đổi về mạng thì chạy thêm bài test nhiều tiến trình (1 host, 3 client, 1 người thừa):
     `powershell -ExecutionPolicy Bypass -File tests/run_net_smoke.ps1`
     Thay đổi về Trạm bơm, Diễn tập hay búa/quái chịu đòn thì chạy thêm biến thể tương ứng (chạy từng bài một, chạy liền nhau có thể trượt vì cổng chưa nhả):
     `powershell -ExecutionPolicy Bypass -File tests/run_net_smoke.ps1 -PumpStation`
     `powershell -ExecutionPolicy Bypass -File tests/run_net_smoke.ps1 -Practice`
     `powershell -ExecutionPolicy Bypass -File tests/run_net_smoke.ps1 -Combat`
     Thay đổi về sổ tay / hồ sơ thì chạy thêm:
     `godot --headless --path . res://tests/profile_smoke.tscn`
     Thay đổi về bố cục Văn phòng hay tải màn thì chạy thêm:
     `godot --headless --path . res://tests/office_layout_smoke.tscn`
     Xuất bản build cho bạn bè (exe + LICENSES.txt + HOW_TO_PLAY.txt, nén thành `build/NightShift.zip`):
     `powershell -ExecutionPolicy Bypass -File tests/export_build.ps1`
  4. Nói rõ người dùng cần chạy thử gì trong editor (bao nhiêu instance, bấm gì, kết quả mong đợi).
- Báo cáo cho người dùng bằng **tiếng Việt**: đã làm gì, file nào, đã kiểm tra gì, chưa kiểm tra gì.
- Không nói "đã chạy được" nếu chưa thực sự chạy.
