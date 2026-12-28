#!/bin/sh
# Bangun versi uji lalu jalanin semua tes lawan SIX dan Edunex tiruan di Mac ini. Nggak nyentuh widget yang kepasang.
# Pakai: uji/jalan.sh [folder hasil]
# Satu-satu: yang selesai duluan ngapus simpanan punya yang lain.
set -u
U=$(cd "$(dirname "$0")" && pwd); H=${1:-$(mktemp -d)}; mkdir -p "$H/kode/web"
cp "$U"/../*.swift "$U/../build.sh" "$H/kode/"; cp "$U"/../web/* "$H/kode/web/"
FLAGS=-DTEST ID=local.widgetkuliah.uji EXTRA='<key>NSAppTransportSecurity</key><dict><key>NSAllowsLocalNetworking</key><true/></dict>' "$H/kode/build.sh" > "$H/build.log" 2>&1 || { grep error: "$H/build.log"; exit 1; }
APP="$H/kode/Widget Kuliah.app"
# Harus bisa kebuka di chip Apple dan Intel, dari macOS 14.0
[ "$(vtool -show-build "$APP/Contents/MacOS/WidgetKuliah" | grep -c 'minos 14\.0$')" = 2 ] || { echo "rakitan: bukan dua chip atau bukan macOS 14.0"; exit 1; }
# "pelan" makan 80 detik
# UJI="kumpul six" uji/jalan.sh : cuma tes yang disebut
SEMUA="versi klik tampilan tua edu six hadir1 hadir2 hadir3 hadir4 kumpul kumpul2 kacau1 kacau2 pelan"
for i in $SEMUA; do   # tiap tes punya kembaran dengan simpanan sendiri, biar bisa jalan barengan
  rm -rf "$H/$i.app"; cp -R "$APP" "$H/$i.app"; /usr/libexec/PlistBuddy -c "Set CFBundleIdentifier local.widgetkuliah.uji.$i" "$H/$i.app/Contents/Info.plist"; codesign --force --sign - "$H/$i.app" 2>/dev/null
done
export PYTHONDONTWRITEBYTECODE=1
python3 "$U/sixpalsu.py" "$U/rekaman" > "$H/six.port" & S=$!
python3 "$U/sixpalsu.py" "$U/rekaman" > "$H/hadir1.port" & D=$!
python3 "$U/sixpalsu.py" "$U/rekaman" > "$H/hadir2.port" & D2=$!
python3 "$U/sixpalsu.py" "$U/rekaman" > "$H/hadir3.port" & D3=$!
python3 "$U/sixpalsu.py" "$U/rekaman" > "$H/hadir4.port" & D4=$!
python3 "$U/edupalsu.py" > "$H/kumpul2.port" & Y2=$!
python3 "$U/rilispalsu.py" > "$H/versi.port" & V=$!
LAIN="$V"; for i in kacau1 kacau2 pelan; do python3 "$U/edupalsu.py" > "$H/$i.port" & LAIN="$LAIN $!"; python3 "$U/sixpalsu.py" "$U/rekaman" > "$H/$i-six.port" & LAIN="$LAIN $!"; done
python3 "$U/edupalsu.py" > "$H/edu.port" & E=$!
python3 "$U/edupalsu.py" > "$H/tua.port" & Z=$!
python3 "$U/edupalsu.py" > "$H/kumpul.port" & Y=$!
trap 'kill $LAIN $S $D $D2 $D3 $D4 $E $Z $Y $Y2 2>/dev/null; wait $LAIN $S $D $D2 $D3 $D4 $E $Z $Y $Y2 2>/dev/null; for i in $SEMUA; do defaults delete local.widgetkuliah.uji.$i; rm -rf "$HOME/Library/Caches/local.widgetkuliah.uji.$i" "$HOME/Library/HTTPStorages/local.widgetkuliah.uji.$i" "$HOME/Library/WebKit/local.widgetkuliah.uji.$i"; done >/dev/null 2>&1' EXIT
n=0; until { [ -s "$H/versi.port" ] && [ -s "$H/kacau1.port" ] && [ -s "$H/kacau1-six.port" ] && [ -s "$H/kacau2.port" ] && [ -s "$H/kacau2-six.port" ] && [ -s "$H/pelan.port" ] && [ -s "$H/six.port" ] && [ -s "$H/hadir1.port" ] && [ -s "$H/hadir2.port" ] && [ -s "$H/hadir3.port" ] && [ -s "$H/hadir4.port" ] && [ -s "$H/kumpul2.port" ] && [ -s "$H/kumpul.port" ] && [ -s "$H/edu.port" ] && [ -s "$H/tua.port" ]; } || [ $n -gt 50 ]; do sleep 0.1; n=$((n+1)); done
tes() { # nama, aplikasi, variabel lingkungan...
  case " ${UJI:-$1} " in *" ${1%%-*} "*|*" $1 "*) ;; *) return 0;; esac
  nama=$1; app="$2/Contents/MacOS/WidgetKuliah"; shift 2; mkdir -p "$H/$nama"
  t=$(date +%s); env FX="$U/rekaman" UJI_OUT="$H/$nama" "$@" "$app" > "$H/$nama.log" 2>&1 & p=$!
  perl -e 'sleep 240; kill 9, shift' $p & w=$!   # macet: dimatiin paksa
  wait $p; k=$?; kill $w 2>/dev/null; wait $w 2>/dev/null
  b=$(wc -l < "$H/$nama.log" | tr -d ' '); echo "$nama: exit $k, $b baris, $(($(date +%s) - t)) detik"; [ $k = 0 ] && [ "$b" -gt 3 ]
}
tua() { r=0; for t in isi pakai ingat; do tes tua-$t "$H/tua.app" UJI_TUA=$t UJI_EDU="http://localhost:$(cat "$H/tua.port")" || r=1; done; return $r; }
tes versi "$H/versi.app" UJI_RILIS="http://localhost:$(cat "$H/versi.port")/orang/widget/releases/latest" & P13=$!
tes klik "$H/klik.app" UJI_JS="$U/klik.js" & P1=$!
tes tampilan "$H/tampilan.app" UJI_JS="$U/tampilan.js" & P2=$!
tua & P3=$!
tes edu "$H/edu.app" UJI_EDU="http://localhost:$(cat "$H/edu.port")" & P4=$!
tes six "$H/six.app" UJI_SIX="http://localhost:$(cat "$H/six.port")" & P5=$!
tes hadir1 "$H/hadir1.app" UJI_HADIR=1 UJI_SIX="http://localhost:$(cat "$H/hadir1.port")" & P6=$!
tes hadir2 "$H/hadir2.app" UJI_HADIR=2 UJI_SIX="http://localhost:$(cat "$H/hadir2.port")" & P8=$!
tes hadir3 "$H/hadir3.app" UJI_HADIR=3 UJI_SIX="http://localhost:$(cat "$H/hadir3.port")" & P9=$!
tes hadir4 "$H/hadir4.app" UJI_HADIR=4 UJI_SIX="http://localhost:$(cat "$H/hadir4.port")" & P11=$!
KACAU=${KACAU:-$(date +%s)}; for i in 1 2; do tes kacau$i "$H/kacau$i.app" UJI_KACAU=$((KACAU + i)) UJI_SIX="http://localhost:$(cat "$H/kacau$i-six.port")" UJI_EDU="http://localhost:$(cat "$H/kacau$i.port")" & eval "K$i=$!"; done   # biji acaknya: KACAU=...
tes pelan "$H/pelan.app" UJI_PELAN=1 UJI_EDU="http://localhost:$(cat "$H/pelan.port")" & P12=$!
tes kumpul2 "$H/kumpul2.app" UJI_KUMPUL=2 UJI_EDU="http://localhost:$(cat "$H/kumpul2.port")" & P10=$!
tes kumpul "$H/kumpul.app" UJI_KUMPUL=1 UJI_EDU="http://localhost:$(cat "$H/kumpul.port")" & P7=$!
gagal=0; for p in $P1 $P2 $P3 $P4 $P5 $P6 $P7 $P8 $P9 $P10 $P11 $P12 $P13 $K1 $K2; do wait $p || gagal=1; done
echo "Hasil: $H"; exit $gagal
