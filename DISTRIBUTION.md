# สร้าง TouchEdge สำหรับเผยแพร่นอก Mac App Store

ใช้คู่มือนี้เมื่อเตรียมไฟล์ดาวน์โหลดสำหรับ GitHub Release ส่วนการ build เพื่อทดลองบนเครื่องใช้ `./build.sh build` ตาม [README](README.md)

## เตรียมเครื่องสำหรับลงลายเซ็น

1. ติดตั้ง Xcode ที่มี macOS SDK 26 ขึ้นไปและใช้ Command Line Tools ของ Xcode นั้น
2. ให้ผู้มีสิทธิ์ของทีมสร้างหรือติดตั้งใบรับรอง **Developer ID Application** พร้อม private key ใน Keychain ของเครื่อง build ตรวจชื่อเต็มของใบรับรองด้วย `security find-identity -v -p codesigning` ดู [คู่มือ Developer ID ของ Apple](https://developer.apple.com/help/account/certificates/create-developer-id-certificates/)
3. ตั้งโปรไฟล์สำหรับ Apple notary service ใน Keychain คำสั่งจะขอ app-specific password ผ่านพรอมต์ ใช้ข้อมูลบัญชีของทีมที่ลงลายเซ็น

   ```sh
   xcrun notarytool store-credentials TouchEdge --apple-id "<Apple ID>" --team-id "<Team ID>"
   ```

## Build และตรวจ ZIP

รันจาก checkout สะอาดของ commit ที่จะเผยแพร่ ใช้ชื่อใบรับรองตามที่เครื่องแสดง

```sh
./release.sh "Developer ID Application: Name (TEAMID)" TouchEdge
```

สคริปต์รันทดสอบ สร้างบันเดิล arm64 และลงลายเซ็นพร้อม hardened runtime และ secure timestamp จากนั้นส่ง ZIP ให้ Apple เมื่อสถานะเป็น `Accepted` จะ staple ticket เข้ากับแอป แพ็ก ZIP ใหม่ และแตกไฟล์เพื่อตรวจลายเซ็น ticket และนโยบายการแจกจ่าย สคริปต์ส่งออกไฟล์ `build/releases/TouchEdge-<version>-macOS-arm64.zip` เมื่อการตรวจทั้งหมดผ่าน ดู [ขั้นตอน notarization ของ Apple](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow)

ใช้ submission ID ที่แสดงเพื่อตรวจสถานะหรืออ่าน log หาก Apple ยังประมวลผลหลังหมดเวลารอ ให้ตรวจรายการเดิมก่อนส่งอีกครั้ง

```sh
xcrun notarytool info "<submission ID>" --keychain-profile TouchEdge
xcrun notarytool log "<submission ID>" --keychain-profile TouchEdge
```

ก่อนเผยแพร่ ให้ลองบันเดิลที่แตกจาก ZIP บน MacBook ที่ใช้ Gatekeeper ตามปกติ ตรวจว่าแอปเปิดขึ้นในโหมดทดลอง อ่านท่าจริงจากแทร็กแพดได้ และให้สิทธิ์ Accessibility เพื่อใช้คำสั่งจริงได้ จากนั้นแนบ ZIP เดิมกับ tag ของ commit ที่ใช้ build
