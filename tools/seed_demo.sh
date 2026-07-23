#!/usr/bin/env bash
# Carify demo data seeder.
#
# Creates a realistic dataset by going through the real Firebase auth +
# authenticated API flow (no DB writes that bypass the model). Idempotent:
# already-existing Firebase users are signed in instead of recreated, and
# already-existing Mongo profiles aren't duplicated.
#
# Run from anywhere; assumes the backend is at http://localhost:3000.

API_KEY="AIzaSyAohe_GccmkLhDsYEd1lPH06SRf-2Dt3Zg"
API="http://localhost:3000"
PWD_DEMO="carify1234"   # all demo accounts share the same password
GREEN='\033[0;32m'; RED='\033[0;31m'; NC='\033[0m'
say() { echo -e "${GREEN}$1${NC}"; }
err() { echo -e "${RED}$1${NC}"; }

# ---- helpers ----

# firebase_signup_or_signin EMAIL PWD → echoes "uid|idToken"
firebase_auth() {
  local email="$1" pwd="$2"
  local r=$(curl -s -X POST \
    "https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=$API_KEY" \
    -H 'Content-Type: application/json' \
    -d "{\"email\":\"$email\",\"password\":\"$pwd\",\"returnSecureToken\":true}")
  local uid=$(echo "$r" | python -c "import json,sys;d=json.load(sys.stdin);print(d.get('localId',''))" 2>/dev/null)
  local tok=$(echo "$r" | python -c "import json,sys;d=json.load(sys.stdin);print(d.get('idToken',''))" 2>/dev/null)
  if [ -z "$tok" ]; then
    r=$(curl -s -X POST \
      "https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=$API_KEY" \
      -H 'Content-Type: application/json' \
      -d "{\"email\":\"$email\",\"password\":\"$pwd\",\"returnSecureToken\":true}")
    uid=$(echo "$r" | python -c "import json,sys;d=json.load(sys.stdin);print(d.get('localId',''))" 2>/dev/null)
    tok=$(echo "$r" | python -c "import json,sys;d=json.load(sys.stdin);print(d.get('idToken',''))" 2>/dev/null)
  fi
  echo "${uid}|${tok}"
}

# api_post PATH JSON [TOKEN]
api_post() {
  local path="$1" body="$2" tok="${3:-}"
  local auth=""
  [ -n "$tok" ] && auth="-H Authorization:Bearer\ $tok"
  curl -s -X POST "$API/$path" \
    -H 'Content-Type: application/json' \
    ${tok:+-H "Authorization: Bearer $tok"} \
    -d "$body"
}

api_get() {
  local path="$1" tok="${2:-}"
  curl -s -X GET "$API/$path" \
    ${tok:+-H "Authorization: Bearer $tok"}
}

# Stock image URLs (picsum gives unique-ish thumbnails). Use a small size
# (320x200) — the card thumbnails in the FE render ~150-300 px wide and
# fetching 600x400 was a noticeable first-paint delay on slow networks.
img() { echo "https://picsum.photos/seed/carify-$1/320/200"; }

# ---- 1. Users ----

declare -A USER_UID USER_TOK USER_EMAIL

create_user() {
  local key="$1" email="$2" name="$3" number="$4" type="$5" role="${6:-}"
  local out=$(firebase_auth "$email" "$PWD_DEMO")
  local uid=${out%|*}; local tok=${out#*|}
  if [ -z "$tok" ]; then err "  auth failed for $email"; return 1; fi
  USER_UID[$key]="$uid"
  USER_TOK[$key]="$tok"
  USER_EMAIL[$key]="$email"

  # Register Mongo profile (no-op if exists)
  local r=$(api_post register \
    "{\"name\":\"$name\",\"number\":\"$number\",\"img\":\"$(img u-$key)\",\"type\":\"$type\"}" \
    "$tok")
  local ok=$(echo "$r" | python -c "import json,sys;print(json.load(sys.stdin).get('status',False))" 2>/dev/null)
  say "  [$key] $email  uid=$uid  type=$type  registered=$ok"
}

say "=== Users ==="
# Admin (allow-listed by ADMIN_EMAILS env in middleware/auth.js)
create_user admin   "admin@admin.com"        "Demo Admin"  "03000000000" "admin"        || true
# Sellers
create_user seller1 "ahmad.seller@carify.demo"   "Ahmad Khan"      "03001110001" "Seller Type"
create_user seller2 "fatima.seller@carify.demo"  "Fatima Iqbal"    "03001110002" "Seller Type"
create_user seller3 "bilal.seller@carify.demo"   "Bilal Hassan"    "03001110003" "Seller Type"
create_user seller4 "sara.seller@carify.demo"    "Sara Malik"      "03001110004" "Seller Type"
create_user seller5 "omar.seller@carify.demo"    "Omar Sheikh"     "03001110005" "Seller Type"
# Buyers
create_user buyer1  "zainab.buyer@carify.demo"   "Zainab Ali"      "03002220001" "Buyer Type"
create_user buyer2  "hamza.buyer@carify.demo"    "Hamza Tariq"     "03002220002" "Buyer Type"
create_user buyer3  "ayesha.buyer@carify.demo"   "Ayesha Raza"     "03002220003" "Buyer Type"

# Find k225098 (the real user). If the backend's in-memory Mongo was wiped
# since they signed up, /register will recreate their profile here so the
# rest of the seed (chats, reminders, cart) has someone to attach to.
out=$(firebase_auth "k225098@nu.edu.pk" "Xp956738.")
if [ -z "${out#*|}" ]; then
  err "  k225098 not signed in — skipping per-user data for them"
  K_UID=""; K_TOK=""
else
  K_UID=${out%|*}; K_TOK=${out#*|}
  # Idempotent — server returns "profile already exists" if it's already there
  api_post register \
    "{\"name\":\"Umar\",\"number\":\"03432468375\",\"img\":\"$(img u-k225098)\",\"type\":\"Buyer Type\"}" \
    "$K_TOK" > /dev/null
  say "  [k225098] k225098@nu.edu.pk  uid=$K_UID  (real user, profile ensured)"
fi

# ---- 2. Cars (each seller posts a varied batch) ----

post_car() {
  local tok="$1" title="$2" des="$3" img="$4" price="$5" mile="$6" city="$7" year="$8" \
        brand="$9" reg="${10}" color="${11}" engine="${12}" cap="${13}" trans="${14}" \
        assem="${15}"
  api_post registercar \
    "{\"title\":\"$title\",\"des\":\"$des\",\"img\":[\"$img\"],\"price\":\"$price\",\"milage\":\"$mile\",\"city\":\"$city\",\"year\":\"$year\",\"brand\":\"$brand\",\"register\":\"$reg\",\"color\":\"$color\",\"engine\":\"$engine\",\"enginecapacity\":\"$cap\",\"transmission\":\"$trans\",\"assemble\":\"$assem\"}" \
    "$tok" > /dev/null
}

say
say "=== Cars ==="
# seller1 — Honda dealer
post_car "${USER_TOK[seller1]}" "Honda Civic 2019 Oriel"  "Mint condition, 1.5L Turbo, full company maintained." "$(img car-001)" "3850000" "55000" "Karachi"   "2019" "Honda" "Registered"   "White"  "Petrol" "1500cc" "Automatic" "Used"
post_car "${USER_TOK[seller1]}" "Honda Civic 2022"        "Latest gen, sunroof, 360 cam."                       "$(img car-002)" "8500000" "12000" "Karachi"   "2022" "Honda" "Registered"   "Black"  "Petrol" "1500cc" "Automatic" "Used"
post_car "${USER_TOK[seller1]}" "Honda City 2020"         "Single owner, immaculate interior."                  "$(img car-003)" "3200000" "42000" "Karachi"   "2020" "Honda" "Registered"   "Silver" "Petrol" "1200cc" "Automatic" "Used"
post_car "${USER_TOK[seller1]}" "Honda BR-V 2021"         "7-seater, perfect for family."                       "$(img car-004)" "4100000" "33000" "Karachi"   "2021" "Honda" "Registered"   "Grey"   "Petrol" "1500cc" "Automatic" "Used"
post_car "${USER_TOK[seller1]}" "Honda Civic 2017"        "Reborn, sportier than VTI Oriel."                    "$(img car-005)" "2950000" "78000" "Karachi"   "2017" "Honda" "Registered"   "Red"    "Petrol" "1800cc" "Automatic" "Used"
post_car "${USER_TOK[seller1]}" "Honda Accord 2015"       "Import from Japan, untouched."                       "$(img car-006)" "5200000" "65000" "Karachi"   "2015" "Honda" "Unregistered" "Black"  "Petrol" "2400cc" "Automatic" "Imported"

# seller2 — Toyota
post_car "${USER_TOK[seller2]}" "Toyota Corolla Altis 2020"  "Grande X CVT, ADAS pack."                "$(img car-010)" "4250000" "38000" "Lahore"    "2020" "Toyota"    "Registered" "Pearl White" "Petrol" "1800cc" "Automatic" "Used"
post_car "${USER_TOK[seller2]}" "Toyota Yaris 2021"          "Fuel efficient, lightly driven."         "$(img car-011)" "3100000" "25000" "Lahore"    "2021" "Toyota"    "Registered" "Silver"      "Petrol" "1500cc" "Automatic" "Used"
post_car "${USER_TOK[seller2]}" "Toyota Camry 2023"          "Hybrid, top variant."                    "$(img car-012)" "12500000" "8000" "Lahore"   "2023" "Toyota"    "Registered" "Black"       "Petrol" "2500cc" "Automatic" "Used"
post_car "${USER_TOK[seller2]}" "Toyota Fortuner 2019"       "4x4, leather seats, premium audio."      "$(img car-013)" "9800000" "55000" "Lahore"    "2019" "Toyota"    "Registered" "White"       "Diesel" "2800cc" "Automatic" "Used"
post_car "${USER_TOK[seller2]}" "Toyota Hilux Revo 2018"     "Workhorse, A/T tyres included."          "$(img car-014)" "7500000" "82000" "Lahore"    "2018" "Toyota"    "Registered" "Bronze"      "Diesel" "2800cc" "Manual"    "Used"
post_car "${USER_TOK[seller2]}" "Toyota Prius 2014"          "Hybrid, fuel-saver champion."            "$(img car-015)" "2800000" "120000" "Lahore"   "2014" "Toyota"    "Registered" "Blue"        "Petrol" "1800cc" "Automatic" "Imported"

# seller3 — Suzuki
post_car "${USER_TOK[seller3]}" "Suzuki Cultus 2021"         "AGS, fresh as new."                      "$(img car-020)" "2350000" "32000" "Islamabad" "2021" "Suzuki"  "Registered" "Solid White" "Petrol" "1000cc" "Automatic" "Used"
post_car "${USER_TOK[seller3]}" "Suzuki Alto 2022"           "AGS top variant."                        "$(img car-021)" "2050000" "18000" "Islamabad" "2022" "Suzuki"  "Registered" "Silver"      "Petrol" "660cc"  "Automatic" "Used"
post_car "${USER_TOK[seller3]}" "Suzuki Swift 2017"          "1.3L manual, sporty drive."              "$(img car-022)" "2200000" "85000" "Islamabad" "2017" "Suzuki"  "Registered" "Red"         "Petrol" "1300cc" "Manual"    "Used"
post_car "${USER_TOK[seller3]}" "Suzuki Wagon R 2020"        "Roomy hatchback."                        "$(img car-023)" "2150000" "47000" "Islamabad" "2020" "Suzuki"  "Registered" "Pearl White" "Petrol" "1000cc" "Manual"    "Used"
post_car "${USER_TOK[seller3]}" "Suzuki Mehran 2018"         "Last-gen Mehran, low miles."             "$(img car-024)" "1150000" "62000" "Islamabad" "2018" "Suzuki"  "Registered" "White"       "Petrol" "800cc"  "Manual"    "Used"

# seller4 — European
post_car "${USER_TOK[seller4]}" "BMW 3 Series 2018 320i"     "M-Sport package, full options."          "$(img car-030)" "11500000" "45000" "Karachi"  "2018" "BMW"     "Registered" "Black"       "Petrol" "2000cc" "Automatic" "Imported"
post_car "${USER_TOK[seller4]}" "Mercedes C-Class 2019"      "AMG body kit, panoramic roof."           "$(img car-031)" "13500000" "30000" "Karachi"  "2019" "Mercedes" "Registered" "Silver"      "Petrol" "2000cc" "Automatic" "Imported"
post_car "${USER_TOK[seller4]}" "Audi A4 2017"               "Quattro, fully loaded."                  "$(img car-032)" "8500000" "65000" "Karachi"  "2017" "Audi"    "Registered" "Grey"        "Petrol" "1800cc" "Automatic" "Imported"
post_car "${USER_TOK[seller4]}" "BMW 5 Series 2016"          "Executive saloon, lush ride."            "$(img car-033)" "9500000" "82000" "Karachi"  "2016" "BMW"     "Registered" "White"       "Petrol" "2000cc" "Automatic" "Imported"

# seller5 — Lahori mix
post_car "${USER_TOK[seller5]}" "Nissan Sunny 2022"          "EX salon, single hand-driven."           "$(img car-040)" "5200000" "12000" "Multan"   "2022" "Nissan"   "Registered"   "Pearl White" "Petrol" "1500cc" "Automatic" "Used"
post_car "${USER_TOK[seller5]}" "KIA Sportage 2021"          "AWD, dual-tone, low miles."              "$(img car-041)" "8200000" "28000" "Multan"   "2021" "KIA"      "Registered"   "Black"       "Petrol" "2000cc" "Automatic" "Used"
post_car "${USER_TOK[seller5]}" "Hyundai Tucson 2022"        "Top variant, advanced safety."           "$(img car-042)" "8900000" "16000" "Multan"   "2022" "Hyundai"  "Registered"   "Brown"       "Petrol" "2000cc" "Automatic" "Used"
post_car "${USER_TOK[seller5]}" "MG HS 2021"                 "1.5T DCT, full panoramic roof."          "$(img car-043)" "6500000" "31000" "Multan"   "2021" "MG"       "Registered"   "Red"         "Petrol" "1500cc" "Automatic" "Used"
post_car "${USER_TOK[seller5]}" "DFSK Glory 580 2020"        "Family SUV, well-maintained."            "$(img car-044)" "3800000" "60000" "Multan"   "2020" "DFSK"     "Registered"   "Silver"      "Petrol" "1500cc" "Automatic" "Used"

# k225098 (Umar) posts one car too — so they have something to test "Mark Sold" on
if [ -n "$K_TOK" ]; then
  post_car "$K_TOK" "Honda Civic 2016 (My own)" "Posted from the real account so 'Mark Sold' and 'Delete' show up for me." "$(img car-mine)" "2600000" "98000" "Karachi" "2016" "Honda" "Registered" "Blue" "Petrol" "1800cc" "Automatic" "Used"
fi

CAR_COUNT=$(api_post allcar '' "${USER_TOK[seller1]}" | python -c "import json,sys;print(len(json.load(sys.stdin)['data']))")
say "  total cars now in Mongo: $CAR_COUNT"

# ---- 3. Products ----

post_product() {
  local tok="$1" title="$2" des="$3" img="$4" price="$5"
  api_post registerproduct \
    "{\"title\":\"$title\",\"des\":\"$des\",\"img\":[\"$img\"],\"price\":\"$price\"}" \
    "$tok" > /dev/null
}

say
say "=== Products ==="
post_product "${USER_TOK[seller1]}" "OEM Brake Pads — Honda Civic"   "Genuine Honda, fits 2016-2021."        "$(img p-001)" "6500"
post_product "${USER_TOK[seller1]}" "Honda Spark Plugs (set of 4)"   "NGK Iridium, OEM equivalent."          "$(img p-002)" "4500"
post_product "${USER_TOK[seller1]}" "Cabin Air Filter — Honda"       "Activated carbon, dust+odor."          "$(img p-003)" "1800"
post_product "${USER_TOK[seller1]}" "Honda Civic Floor Mats"         "3D thermoplastic, perfect fit."        "$(img p-004)" "3500"

post_product "${USER_TOK[seller2]}" "Toyota Oil Filter (Genuine)"    "Fits Corolla, Camry, RAV4."            "$(img p-010)" "950"
post_product "${USER_TOK[seller2]}" "Bridgestone Turanza T005 195/65R15" "Single tyre, 2024 stock."          "$(img p-011)" "21500"
post_product "${USER_TOK[seller2]}" "Toyota Wiper Blades (Pair)"     "Aerodynamic, frameless."               "$(img p-012)" "2200"
post_product "${USER_TOK[seller2]}" "AC Compressor — Corolla"        "Refurbished, 6-month warranty."        "$(img p-013)" "28500"

post_product "${USER_TOK[seller3]}" "Volta Battery 65Ah"             "12-month warranty, free fitting."      "$(img p-020)" "16500"
post_product "${USER_TOK[seller3]}" "Engine Oil — Shell Helix 5W-40" "4-litre, fully synthetic."             "$(img p-021)" "8500"
post_product "${USER_TOK[seller3]}" "Headlight Assembly — Suzuki Cultus" "OEM replacement, RHS."             "$(img p-022)" "9500"
post_product "${USER_TOK[seller3]}" "Side Mirror — Wagon R"          "Power-folding, painted."               "$(img p-023)" "5500"

post_product "${USER_TOK[seller4]}" "Brembo Brake Discs (Front)"     "For BMW 3 Series, drilled+slotted."    "$(img p-030)" "42500"
post_product "${USER_TOK[seller4]}" "Mercedes Mobil 1 ESP 5W-30"     "Genuine, 5L pack."                     "$(img p-031)" "18500"
post_product "${USER_TOK[seller4]}" "Audi Cabin Filter"              "Fits A4 B8-B9 chassis."                "$(img p-032)" "3800"

post_product "${USER_TOK[seller5]}" "Tire Pressure Gauge — Digital"  "0.1 PSI accuracy."                     "$(img p-040)" "1500"
post_product "${USER_TOK[seller5]}" "Bosch Wiper Blade 22\""         "Universal, hooked arm."                "$(img p-041)" "1600"
post_product "${USER_TOK[seller5]}" "Castrol GTX 20W-50"             "Mineral oil, 4L."                      "$(img p-042)" "3800"
post_product "${USER_TOK[seller5]}" "Sun Shade (Foldable)"           "Reflective, fits sedans."              "$(img p-043)" "900"

if [ -n "$K_TOK" ]; then
  post_product "$K_TOK" "K-N Air Filter (My own)" "I posted this from my real account." "$(img p-mine)" "5500"
fi

PROD_COUNT=$(api_post allproduct '' "${USER_TOK[seller1]}" | python -c "import json,sys;print(len(json.load(sys.stdin)['data']))")
say "  total products now in Mongo: $PROD_COUNT"

# ---- 4. Admin approves everything (status: false → true) ----

say
say "=== Admin approves all listings ==="
ADMIN_TOK="${USER_TOK[admin]}"
if [ -z "$ADMIN_TOK" ]; then
  err "  admin token missing — skipping approval"
else
  approve_all() {
    local kind="$1" listpath="$2" statuspath="$3"
    local items=$(api_post "$listpath" '' "$ADMIN_TOK" | python -c "
import json,sys
d=json.load(sys.stdin)['data']
print('\n'.join(x['_id'] for x in d if x.get('status') != 'true'))
")
    local n=0
    while IFS= read -r id; do
      [ -z "$id" ] && continue
      api_post "$statuspath" "{\"id\":\"$id\",\"status\":\"true\"}" "$ADMIN_TOK" > /dev/null
      n=$((n+1))
    done <<< "$items"
    say "  approved $n $kind"
  }
  approve_all cars     allcar     statuschange
  approve_all products allproduct statuschangeproduct
fi

# ---- 5. Reminders for k225098 ----

if [ -n "$K_TOK" ]; then
  say
  say "=== Reminders for k225098 ==="
  for r in \
    "Oil change|After 5000km — check level too|2026-06-01|90" \
    "Tire rotation|Front-to-back swap|2026-06-15|180" \
    "Brake inspection|Annual check on pads + rotors|2026-07-01|365" \
    "Coolant top-up|Especially before summer drive|2026-05-25|180" \
    "Registration renewal|Excise office|2026-09-30|365" \
    "Insurance renewal|Adamjee policy renewal|2026-12-15|365" \
    "AC service|Pre-summer gas top-up|2026-04-15|365" \
    "Wiper blade replacement|Replace both blades|2026-08-01|365" \
    "Battery health check|Test before winter|2026-10-15|180" \
    "Wheel alignment|After every 10,000 km|2026-07-20|180"
  do
    IFS='|' read -r title des date freq <<< "$r"
    api_post registerreminder \
      "{\"title\":\"$title\",\"des\":\"$des\",\"date\":\"$date\",\"freq\":\"$freq\"}" \
      "$K_TOK" > /dev/null
  done
  RC=$(api_post allreminder '' "$K_TOK" | python -c "import json,sys;print(len(json.load(sys.stdin)['data']))")
  say "  k225098 reminders total: $RC"
fi

# ---- 6. Chats — k225098 chats with various sellers + buyers ----

if [ -n "$K_TOK" ]; then
  say
  say "=== Chats ==="
  open_chat_and_send() {
    local target_uid="$1" target_label="$2"; shift 2
    local r=$(api_post registerchat "{\"did\":\"$target_uid\"}" "$K_TOK")
    local chat_id=$(echo "$r" | python -c "import json,sys;d=json.load(sys.stdin);print(d.get('message',''))" 2>/dev/null)
    if [ -z "$chat_id" ]; then err "    chat with $target_label failed: $r"; return; fi
    local n=0
    while [ $# -gt 0 ]; do
      api_post addchat \
        "{\"id\":\"$chat_id\",\"data\":{\"sendby\":\"$K_UID\",\"mess\":\"$1\",\"date\":\"$(date -Iseconds)\"}}" \
        "$K_TOK" > /dev/null
      shift
      n=$((n+1))
    done
    say "    chat with $target_label: $n message(s) sent"
  }

  # k225098 → seller1 (Ahmad) — about the Civic
  open_chat_and_send "${USER_UID[seller1]}" "Ahmad Khan (seller1)" \
    "Hi! Is the Civic 2019 Oriel still available?" \
    "Can I see the maintenance history?" \
    "Would you accept 3.7M?"

  # k225098 → seller2 (Fatima) — about Corolla
  open_chat_and_send "${USER_UID[seller2]}" "Fatima Iqbal (seller2)" \
    "Salaam, interested in the Corolla Altis." \
    "Is it possible to come for inspection this weekend?"

  # k225098 → seller3 (Bilal) — about Cultus
  open_chat_and_send "${USER_UID[seller3]}" "Bilal Hassan (seller3)" \
    "Hello, the Cultus 2021 — first or second owner?" \
    "How many km on it?"

  # k225098 → seller4 (Sara) — about BMW
  open_chat_and_send "${USER_UID[seller4]}" "Sara Malik (seller4)" \
    "Is the BMW 320i M-Sport still on the market?" \
    "I'd like to come see it tomorrow if that works." \
    "Could you share the chassis number for an inspection report?"

  # Reverse-direction chat: have a BUYER initiate one with k225098 too
  # so we test both sides of the "show the other party" naming logic.
  REV=$(api_post registerchat "{\"did\":\"$K_UID\"}" "${USER_TOK[buyer2]}")
  REV_ID=$(echo "$REV" | python -c "import json,sys;d=json.load(sys.stdin);print(d.get('message',''))" 2>/dev/null)
  if [ -n "$REV_ID" ]; then
    api_post addchat \
      "{\"id\":\"$REV_ID\",\"data\":{\"sendby\":\"${USER_UID[buyer2]}\",\"mess\":\"Hi, saw your Civic listing. Still around?\",\"date\":\"$(date -Iseconds)\"}}" \
      "${USER_TOK[buyer2]}" > /dev/null
    say "    incoming chat from Hamza Tariq (buyer2): 1 message"
  fi

  # k225098 → admin (the floating-chat button scenario)
  ADMIN_FOR_CHAT="${USER_UID[admin]:-admin@admin.com}"
  open_chat_and_send "$ADMIN_FOR_CHAT" "Demo Admin" \
    "Hi, I'd like a question about my listing." \
    "When does admin verify a posted car?"
fi

# ---- 7. Cart + Orders for k225098 ----

if [ -n "$K_TOK" ]; then
  say
  say "=== Cart + Orders for k225098 ==="

  # Get a few product IDs to add to cart
  PRODS=$(api_post allproduct '' "$K_TOK" | python -c "
import json,sys
d=json.load(sys.stdin)['data']
# Pick 4 products NOT owned by k225098
import os
me = os.environ.get('K_UID','')
mine = [p for p in d if p.get('uid') != me][:4]
for p in mine: print(p['_id'])
")

  i=0
  while IFS= read -r pid; do
    [ -z "$pid" ] && continue
    qty=$((1 + i % 3))
    api_post registercart \
      "{\"pid\":\"$pid\",\"quantity\":\"$qty\",\"type\":\"product\"}" \
      "$K_TOK" > /dev/null
    i=$((i+1))
  done <<< "$(K_UID=$K_UID python -c "import os; print(os.environ.get('PRODS_LIST',''))")"  # workaround unused

  # Simpler: re-read PRODS and loop again (the above had piping subshell issue)
  PRODS=$(api_post allproduct '' "$K_TOK" | python -c "
import json,sys,os
d=json.load(sys.stdin)['data']
me = os.environ.get('K_UID','')
print('\n'.join(p['_id'] for p in d if p.get('uid') != me)[:1000])
")
  i=0
  for pid in $PRODS; do
    [ -z "$pid" ] && continue
    [ $i -ge 4 ] && break
    qty=$((1 + i))
    api_post registercart \
      "{\"pid\":\"$pid\",\"quantity\":\"$qty\",\"type\":\"product\"}" \
      "$K_TOK" > /dev/null
    i=$((i+1))
  done
  say "    cart populated with $i item(s)"

  # Checkout the cart so half ends up as Orders (isbook=true)
  # — then add a fresh item that stays pending.
  api_post checkout '' "$K_TOK" > /dev/null
  say "    checkout done — those $i items now show in Orders (isbook=true)"

  # Add ONE more cart item so the active Cart view isn't empty either
  PRODS2=$(api_post allproduct '' "$K_TOK" | python -c "
import json,sys,os
d=json.load(sys.stdin)['data']
me = os.environ.get('K_UID','')
remaining = [p for p in d if p.get('uid') != me]
if remaining: print(remaining[-1]['_id'])
")
  if [ -n "$PRODS2" ]; then
    api_post registercart \
      "{\"pid\":\"$PRODS2\",\"quantity\":\"1\",\"type\":\"product\"}" \
      "$K_TOK" > /dev/null
    say "    1 extra item added to active cart"
  fi
fi

# ---- 8. Final inventory ----

say
say "=== Final inventory ==="
COUNT() { api_post "$1" "$2" "${USER_TOK[seller1]}" | python -c "import json,sys;print(len(json.load(sys.stdin)['data']))"; }

[ -n "$K_TOK" ] && K_R=$(api_post allreminder '' "$K_TOK" | python -c "import json,sys;print(len(json.load(sys.stdin)['data']))")
[ -n "$K_TOK" ] && K_CHATS=$(api_post allchatbydid '' "$K_TOK" | python -c "import json,sys;print(len(json.load(sys.stdin)['data']))")
[ -n "$K_TOK" ] && K_CART=$(api_post allcart '' "$K_TOK" | python -c "import json,sys;print(len(json.load(sys.stdin)['data']))")
[ -n "$K_TOK" ] && K_ORDERS=$(api_post allcart '' "$K_TOK" | python -c "import json,sys;d=json.load(sys.stdin)['data'];print(sum(1 for x in d if x.get('isbook')=='true'))")

say "  cars       $(COUNT allcar '')"
say "  products   $(COUNT allproduct '')"
say "  k225098 reminders  ${K_R:-?}"
say "  k225098 chats      ${K_CHATS:-?}"
say "  k225098 cart       ${K_CART:-?}"
say "  k225098 orders     ${K_ORDERS:-?}"
