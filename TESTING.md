# ผลการทดสอบ

## ตรวจ syntax

รัน `node --check` กับ `app.js`, `site-admin.js`, `admin/core.js`, `admin/ui.js`, `admin/pages/vehicles.js`, `admin/pages/theme.js`, `website.js` — ผ่านทั้งหมดก่อนเริ่มแก้ `admin/core.js`.

หลังแก้ `admin/core.js` ให้รันคำสั่งเดิมซ้ำ.

## ยังไม่ได้ทดสอบ

- การเปิดทุกหน้าในเบราว์เซอร์, console errors, responsive widths, file:// và localhost.
- การจำลอง localStorage quota, corrupted keys และหลายแท็บในเบราว์เซอร์.
- flow เพิ่ม/แก้/เผยแพร่สำหรับแต่ละหน้าหลังบ้าน.
