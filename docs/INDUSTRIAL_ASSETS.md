# Asset ca Kho trung chuyển và Xưởng may

Hai ca dùng tỉ lệ mét của Godot. Hình ảnh quái và các phần va chạm gameplay được dựng riêng. Khi thay model Blender, giữ mốc đặt quái, vùng va chạm, mốc âm thanh và nhịp báo trước như hiện tại.

| Asset | Đang dùng | Khi thay bằng model Blender |
| --- | --- | --- |
| Hàm Cân | Thân bọc đai dệt, bốn chân có khớp, mắt hổ phách, càng thép có răng. Hai càng rung cùng nhịp báo trước khi lao. [CargoJaw](../features/monster/cargo_jaw.gd) | Xuất GLB hướng mặt về `-Z`, gốc đặt ở mặt sàn. Tách hai càng tại `Rig/JawLeft` và `Rig/JawRight`. Giữ tư thế cúi thấp, độ mở càng khi báo và điểm cầm đồ trước miệng. |
| Áo Lộn Mặt | Các tà vải xếp nếp, tay có khớp và ngón, đường chỉ chuyển động và tăng sáng khi sắp lao. [SeamStalker](../features/monster/seam_stalker.gd) | Xuất GLB hướng mặt về `-Z`. Giữ `Rig/Arm0` đến `Rig/Arm3` và `Rig/FalseSign` có điểm gắn riêng. Để đường chỉ và bàn tay cầm biển nhìn được bằng đèn pin từ đầu hành lang. |
| Kệ pallet, bàn máy may, kệ vải | Khung thép có thanh giằng, hộp dán nhãn, cuộn vải có lõi, bàn có ngăn kéo và bàn đạp. Thân máy may dùng model Poly by Google, CC BY 3.0. [IndustrialFurniture](../features/props/industrial_furniture.gd) · [Model máy may](https://poly.pizza/m/dwLFqHHYBxB) | Giữ gốc ở giữa đáy và kích thước theo `SIZES`. Nếu đổi footprint, kiểm tra lại navmesh và đường chở đồ cồng kềnh. |
| Bộ đồ nhặt công nghiệp | Tám mẫu có dáng riêng, gồm máy quét cầm tay, cân có bàn đo, hai kiểu kiện, khay cữ may, mô-tơ, suốt chỉ và thùng vải mở nắp. Model Kenney ban đầu lưu trong `ItemData` làm phương án dự phòng. [Mẫu đồ nhặt](../features/items/industrial_loot_art.gd) | Đặt `visual_kind` thành `IMPORTED` để dùng model GLB trong `ItemData`. Khi thay model, kiểm tra hộp va chạm tính từ model và giữ chiều ngang của món cồng kềnh dưới kích thước thông thủy ở cửa. |
| Băng tải, máy quét, máy công nghiệp và thùng | Factory Kit 3.0 của Kenney, định dạng GLB. Dùng cho đồ cảnh và model dự phòng của đồ nhặt. [Nguồn và giấy phép](../CREDITS.md) | Mở GLB qua tính năng import glTF của Blender. Giữ vật liệu xám và tối để biển chỉ đường và tín hiệu trên cơ thể quái nổi rõ khi cầm đèn pin. |

## Kiểm tra sau khi thay model

- Thử Hàm Cân với đồ nhử. Từ ngoài làn vẫn phải thấy cả thân quay, càng mở và kiện bị kéo về ô hàng giữ.
- Thử hai cửa Xưởng ở hai phía. Từ lối vào phải đọc được ký hiệu A/B, thấy đường chỉ chuyển động và nhận ra tay đang giữ biển. Cửa tạm mở phải nhường người và hàng ở khe cửa trước khi đóng.
- Dùng hai instance qua localhost. Cả hai máy phải thấy cùng mẫu quái, cảnh báo, cửa và kiện bị giữ. Sau đó đi một vòng qua Radmin và thử giao tiếp khi tắt âm thanh.

## Chụp ảnh trong Godot

Scene `IndustrialAssetCapture` xuất từng model, từng món đồ nhặt, tư thế bung tay và hai góc nhìn trong màn. Chạy với Forward+ và chỉ định thư mục ảnh bằng `--out`. [Scene chụp ảnh](../tests/industrial_asset_capture.tscn)

```powershell
godot --path . --resolution 1280x900 res://tests/industrial_asset_capture.tscn -- --out=D:/DuAnLinhTinh/lethalCompany/build/asset_gallery
```
