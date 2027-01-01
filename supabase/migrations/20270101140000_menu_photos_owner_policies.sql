$dst = "C:\Users\EDU\Downloads\ci-check-fr06"
Copy-Item "$src\lib\features\auth\presentation\login_screen.dart" "$dst\lib\features\auth\presentation\login_screen.dart" -Force
Copy-Item "$src\lib\features\menu\data\menu_repository.dart" "$dst\lib\features\menu\data\menu_repository.dart" -Force
Copy-Item "$src\lib\features\menu\data\supabase_menu_store.dart" "$dst\lib\features\menu\data\supabase_menu_store.dart" -Force
Copy-Item "$src\lib\features\menu\data\menu_photo_store.dart" "$dst\lib\features\menu\data\menu_photo_store.dart" -Force
Copy-Item "$src\lib\features\menu\presentation\menu_item_form_screen.dart" "$dst\lib\features\menu\presentation\menu_item_form_screen.dart" -Force
Copy-Item "$src\qr-menu\script.js" "$dst\qr-menu\script.js" -Force
Copy-Item "$src\qr-menu\style.css" "$dst\qr-menu\style.css" -Force
Copy-Item "$src\supabase\migrations\20261231120000_public_menu_sold_out.sql" "$dst\supabase\migrations\20261231120000_public_menu_sold_out.sql" -Force