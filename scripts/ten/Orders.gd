extends RefCounted

const TITLES := ["", "İlk Nöbet", "Çitin Ötesi", "Kör Orman", "Yeraltı Hattı",
	"Kayıp Personel", "Frekans", "İkinci Ses", "Sessiz Kule", "Son Vardiya", "Devir Teslim"]

const BRIEF := ["",
	"Akşam yoklamasında bir kişi eksikti. Nöbeti devralırken masada iki bardak saydım. Biri hâlâ sıcak.\n\nMerdivenden kulübeye çık. Çitteki hışırtıyı 03’ten kontrol et. Örümcek tellere asılınca panelden elektrik ver. Kameraları 1–9 ve 0 ile seç. Aküyü dinlendirmek için Esc ile çık.",
	"Sabah telleri ölçtük. Akım normal. Öbür tarafta izler telin altından geçiyor.\n\n04’teki beyaz çizgileri izle. Örümceği kapağın üzerinde gördüğünde paneldeki düşürme tuzağını çalıştır. Erken açarsan mekanizma bir süre kilitlenir. Ekran kararıyorsa yüzdeye güvenme. Panelde şarjı kontrol et.",
	"Dün gece batı kulesi çamların tepesinde bir nöbetçi gördüğünü söyledi. Bu sabah listede yine aynı isim eksik.\n\nÖn camdan sağ tuşla ağaçları tara. Alttan hızlı ayak sesleri gelirse ANA kapıyı kapat. Bu geceden itibaren ölüm seni üçüncü gecenin başına döndürür.",
	"Bakım ekibi doğu kolunu ve batı arşivini açtı. Duvarların içinde sürtünen bir şey var.\n\nYavaş olanı önce A, sonra B ve C kapılarını sırayla kapatıp geri sür. Ana kapı onu tutmaz. Aşağıdaki yerel kumandayı da kullanabilirsin. 05–10 arasında Duran’ı görürsen kanalı değiştirme.",
	"İçtima kaydında bir siluet tam kırk dakika kıpırdamıyor. Arkasındaki er, adamın yüzünü hiç görmediğine yemin etti.\n\n02’de sırt numarasını oku. Panelden o numarayı işaretle. Kurtarma ekibi yalnız o eri devreden çıkaracak. Aşağıda hücreleri kontrol et. Dolaba fener tutarak bak, girmek için ışığı söndür.",
	"Kuşlar bu sabah uçmayı aynı anda bıraktı. Sağ kalan birinin ayağındaki bakır halka, telsiz açılınca ısınmaya başladı.\n\n02’de sürü belirdiğinde sinyal kesiciyi çalıştır. Tünelde sarı işaretleri takip et. İkinci kulübe bu gece açıldı.",
	"Telsizde dün kendi sesimi duydum. Henüz söylemediğim bir cümleyi bitiriyordum. Röle odasının mührünü söktüler.\n\nTünelin tamamı açık. Batı kolunun sonundaki röle kaydını dinle. İşaretsiz sesler emir verebilir. Dönüş yolunda izler görürsen çabuk karar ver. Yol sabaha kadar kapanabilir.",
	"Kule hattında tek cümle var. “Beni görmediği için yaşıyorum.”\n\nKule uyardığında 02’deki varlığa hiçbir silah işlemez. Kulübeye dön, üç perdeyi kapat, iç ışığı ve feneri söndür. Ekranlardan ayrıl, altı saniye hareket etme. Kâtip ekrana yazarsa bakmayı bırak.",
	"Üçüncü bölük mevziden ayrılma emrini iki kez aldı. İkisini de komutan vermemiş. Erler artık kimseye güvenmiyor.\n\nÇakışan temaslarda önce süresi kısa olanı durdur. Ön kulübeye biri girerse arka panelden sürgüyü çek. Bakanlık hattı bazen bir dakikadan uzun süre sessiz kalır.",
	"Bakanlıkla irtibat kesildi. Ana komutan telsizi çalışmıyor. Erler rütbelilerin emirlerini reddediyor. Kışlada bu nöbeti en uzun süre tutan sensin.\n\nYerel savunmayı ayakta tut. Karar yetkisi sana devredilirse telefonun başından ayrılma. Verdiğin son emir geri alınamaz."]

const DAWN := ["",
	"Altı oldu. Bardağın altındaki kâğıtta tek bir rakam var. 17. Nöbet çizelgesinin on yedinci satırı jiletle kazınmış.",
	"Tuzağın tabanından bir asker düğmesi çıktı. Telin ötesinde çam dalları kırılıyor. Yerden altı metre yukarıda.",
	"Sisin içinde yoklama aldık. On yediye gelince cevabı altımızdan duyduk. Bakım astsubayı arşivin anahtarını bıraktı.",
	"Arşivden çıkarılan dolap listesi nihayet imzalandı. 17 numara Mahir Kaya. Kayıp bildiriminin üstünde yarının tarihi var.",
	"Kurtarılan er bir cümle kurabildi. “Kuşlar yukarıdan bakıyor, o da onların gözünden bizi sayıyor.”",
	"Kuşlar dağıldığında telsizden kanat sesi gelmeye devam etti. Frekansın kaynağı eski yeraltı rölesi.",
	"Rölenin bakır kablosunu kestiler. Ahizeyi yerine koyarken kendi sesim bana iyi geceler diledi.",
	"Sabah kuleden nöbetçi indirmeye gittik. Merdivende tek bir ayak izi yok. İçeride üç gecedir kimse bulunmuyormuş.",
	"Şafak sökmeden bakanlık hattı bir kez açıldı. Yetkili, hat geri gelene kadar yerel telefonu açık tutmamızı söyledi. Sonra her şey sustu."]

# Absolute shift times in real seconds. Consequences are driven by Shift, never by this list.
const CONTACTS := [
	{},
	{24:"tree", 54:"fence", 117:"boar", 155:"fence", 219:"fence", 265:"tree", 319:"fence", 383:"fence", 452:"tree", 493:"fence", 564:"fence", 642:"fence"},
	{44:"pit", 103:"fence", 167:"pit", 216:"fence", 278:"tree", 313:"pit", 367:"fence", 429:"pit", 485:"fence", 537:"pit", 596:"fence", 663:"pit"},
	{29:"tree", 68:"fence", 114:"fast", 167:"pit", 223:"fence", 271:"fast", 316:"pit", 375:"tree", 412:"fast", 443:"pit", 507:"fast", 547:"fence", 590:"fast", 635:"pit", 692:"fast"},
	{53:"slow", 131:"fast", 179:"fence", 260:"pit", 311:"slow", 376:"boar", 427:"fast", 489:"pit", 544:"slow", 590:"fence", 660:"fast"},
	{41:"soldier", 120:"fence", 192:"slow", 245:"pit", 315:"fast", 344:"soldier", 410:"tree", 458:"fence", 523:"pit", 541:"fast", 598:"soldier", 676:"slow"},
	{42:"birds", 99:"slow", 140:"fence", 210:"soldier", 275:"pit", 291:"fast", 362:"fence", 420:"slow", 482:"soldier", 538:"birds", 586:"fast", 612:"pit", 677:"fence"},
	{48:"fast", 85:"pit", 144:"slow", 201:"soldier", 260:"tree", 288:"fence", 301:"fast", 368:"pit", 417:"slow", 453:"fence", 516:"soldier", 568:"pit", 595:"fast", 631:"slow", 688:"fence"},
	{39:"apex", 140:"soldier", 181:"fast", 216:"pit", 263:"birds", 305:"slow", 338:"fence", 403:"apex", 489:"fast", 535:"soldier", 566:"pit", 613:"fence", 657:"slow", 684:"fast"},
	{24:"fence", 47:"fast", 86:"soldier", 116:"pit", 173:"apex", 254:"slow", 264:"fence", 313:"birds", 348:"fast", 377:"pit", 405:"soldier", 447:"tree", 468:"slow", 503:"fast", 540:"apex", 613:"fence", 635:"soldier", 653:"pit", 688:"fast"},
	{21:"pit", 50:"slow", 78:"fence", 101:"soldier", 137:"fast", 166:"birds", 189:"pit", 208:"slow", 240:"fence", 269:"apex", 340:"soldier", 347:"fast", 379:"pit", 389:"fence", 426:"slow", 451:"birds", 457:"fast", 482:"soldier", 503:"fence", 511:"pit", 518:"fast", 532:"slow", 536:"soldier", 544:"fast", 560:"birds", 573:"soldier", 587:"pit", 594:"fence", 597:"fast", 610:"slow", 614:"birds", 620:"fast"},
]

const RADIO := [
	{},
	{8:"KULE  /  Dört, sesin geliyor. Camın önünü sana bıraktık. Arka tarafı monitörden izle.",
	93:"ÇAVUŞ  /  Tel sağlam. Bir daha dayanırsa akımı yine sen vereceksin.", 173:"NÖBETÇİ  /  Şu ikinci çay kimin? Burada tek başımayım.",
	259:"KULE  /  Dört, önündeki üçüncü çamı görüyor musun? Dalları rüzgâra ters yatıyor.", 357:"SANTRAL  /  On yedi ararsa adını deftere yazma.",
	450:"ER CAN  /  Biri merdiveni çıktı sandım. Kapağın altında bir bardak tıngırdadı.", 584:"KULE  /  Kulübenin ışığını sayabiliyorum. Bir de aşağıda var. Orada pencere yok ki.", 700:"SANTRAL  /  On yedi henüz dönmedi. Bir sonraki nöbet de sende."},
	{11:"BAKIM  /  Doğudaki kapak tek atımlık. Üstüne basmasını bekle.", 91:"ER CAN  /  Düşerken metal sesi duydun mu? Üzerinde bir şey taşıyor.",
	238:"KULE  /  Yağmur teldeki izleri siliyor. Çamların tepesine de bak.", 392:"SANTRAL  /  Açık unutulan bir mikrofon var. Her nefeste toprak dökülüyor.",
	482:"ER CAN  /  Bizim bölük düğmesi. Nereden bulmuş olabilir?", 626:"KULE  /  Su, tünelin duvarından içeri sızıyor. Birisi alttan koşarsa duyarsın."},
	{7:"KULE  /  Ön orman. Dürbünü kaldır, gövdeyi yukarı doğru takip et.", 73:"BAKIM  /  Ana kapının mandalını yeniledik. Koşu sesi duyarsan kapat.",
	222:"ER CAN  /  Adımı fısıldadı. Ben henüz kendimi tanıtmamıştım.", 360:"KULE  /  Dallar yeniden oynuyor. Bu sefer yere hiç bakma.",
	477:"SANTRAL  /  İkinci bardakta parmak izi yok. Çay hâlâ sıcak.", 565:"BAKIM  /  Batı arşivinin anahtarını sabaha getiririm."},
	{9:"BAKIM  /  Soldaki arşivi açtım. Kapağın altından ilerle, kavşakta batıya dön.", 102:"KULE  /  Kapılar açılınca izler hep doğuya gidiyor.",
	221:"ER CAN  /  Dolabın kapağına içeriden isim kazınmış.", 399:"SANTRAL  /  Kaya, Mahir. Dolap on yedi. Teslim tarihi yarın.",
	568:"KULE  /  Sabahki sayımda kaskları çıkaracağız. Birbirimizi tanımamız gerek.", 701:"ER CAN  /  Şu an içtimada bir kişi fazlayız."},
	{6:"SIHHİYE  /  Kayıp kişi son kez avluda görüldü. Numarayı doğrulayınca ekibi yollarım.", 98:"ER CAN  /  Arkasını döndüğünde benim yüzüm vardı.",
	279:"KULE  /  Yüzlerine bakma. Sırtlarındaki rakamlar hâlâ doğru.", 395:"SANTRAL  /  Frekans boş. Ama şu an kuşların hepsini duyuyorum.",
	503:"SIHHİYE  /  Bilinci açılanlar aynı çamı gösteriyor.", 658:"ER CAN  /  Yukarıda dizilmişler. Kuşlar kışlanın şeklini aldı."},
	{8:"BAKIM  /  İkinci kanal gökyüzünü tarıyor. Sürü yaklaşırsa sinyali kes.", 176:"SIHHİYE  /  Yere düşen kuşlar ayıldı. Hepsi birden kuzeye döndü.",
	330:"KULE  /  Dört, sen az önce bizi mi çağırdın?", 402:"ER CAN  /  Sesini duydum. Yemin ederim sendin.", 574:"SANTRAL  /  Eski röleye hâlâ akım gidiyor. Yarın açıyoruz.", 701:"—  /  Yarın açıyoruz."},
	{10:"BAKIM  /  Batı kolu serbest. Arşivi geç, hattın sonuna kadar yürü.", 112:"—  /  Dört, ben senim. Ana kapıyı açık bırak.",
	222:"ER CAN  /  Röleden gelen emirleri duyunca teğmen kulaklığını attı.", 320:"—  /  Kayıt tamam. Şimdi gözlerini kapat.",
	472:"KULE  /  Telsizin çağrı işareti yoksa dinleme.", 547:"—  /  Şu anda masanın altında bekliyorum.", 670:"KULE  /  Ormanda bir şey var. Başımı çevirince kuleye yaklaşıyor."},
	{9:"KULE  /  Orman susarsa ışıkları söndür. Perdeleri çek. Kıpırdama.", 113:"ER CAN  /  Kuledeki nöbetçi izinde. Kiminle konuşuyorsun?",
	294:"—  /  Beni görmediği için yaşıyorum.", 382:"KULE  /  Arkadaki gölge büyüyor. Hazır ol.", 470:"SANTRAL  /  Kuleye birini yolladım. Geri dönmedi.",
	593:"ER CAN  /  Üç gündür kuleye kimse çıkmamış."},
	{8:"TEĞMEN  /  Mevzini terk etme. Tahliye emri vermedim.", 153:"—  /  Bütün ışıkları açın. Size doğru geliyoruz.",
	232:"ER CAN  /  İki ayrı teğmen var. Hangisine inanacağım?", 330:"BAKANLIK  /  Hat kesilirse telefonu kapatmayın. Biz aramayı sürdüreceğiz.",
	515:"SANTRAL  /  Röle tek başına numara çeviriyor.", 603:"ER CAN  /  Bizi dinleyen biri varsa cevap versin.", 708:"BAKANLIK  /  Dört, duyuyor musun? Biraz bekle…"},
	{4:"SANTRAL  /  Bakanlık hattı düştü. Ana komutan telsizi devre dışı.", 37:"YÜZBAŞI  /  Üçüncü bölük, avluya çıkın. Bu bir emirdir!",
	92:"ER CAN  /  Çıkmıyoruz! Dün bizi de aynı ses çağırdı.", 150:"TEĞMEN  /  Rütbe sökmüyor. Öbür bölük de silahlarını bıraktı.",
	223:"YÜZBAŞI  /  Dört, en tecrübeli nöbetçi sensin. Bütün yetkiyi sana devrediyorum. Emrini telefondan ver.",
	323:"ER CAN  /  Artık yalnız seni dinliyoruz.", 417:"SANTRAL  /  İç hat telefonda. Dış hat hâlâ ölü.", 495:"ER CAN  /  Işıkların bittiği yerde yüzlercesi var.",
	567:"—  /  Onlara koşmalarını söyle.", 639:"ER CAN  /  Her yerdeler! Ne yapalım komutanım?"}
]

const WARN := {
	"tree":"Sağ ön camın karşısındaki çamda dallar kırılıyor. Sağ fareyle dürbünü kaldır.",
	"fence":"Batı telinde yük var. 03’ü kontrol et. Panelden tellere elektrik ver.",
	"pit":"Doğu çiti aşıldı. 04’ü izle. Hedef kapağın üzerindeyken tuzağı aç.",
	"fast":"Tünelde koşu sesi! ANA kapıyı kapat.",
	"slow":"Doğu koridorunda sürtünme. A → B → C sırasıyla geri sür.",
	"soldier":"Avluda bir er dondu. 02’den sırt numarasını oku, panelde işaretle.",
	"boar":"02’de yaban domuzu. Tek tuşla rapor yeterli.",
	"birds":"02’de sürü toplanıyor. Kuşları kurtarmak için sinyali kes.",
	"apex":"KULE  /  02’de gölge! Üç perdeyi çek, ışığı ve feneri söndür. Altı saniye hareketsiz kal."
}
const FAIL := {
	"escapee":"Ayak izleri hücreden çıkıyordu. Görüşünü kes, feneri söndür ve bir dolaba ya da girintiye saklan.",
	"still":"Her kanal değişiminde yaklaştı. Duran’ı bulduğunda kamerayı üzerinde birkaç saniye tut.",
	"echo":"Kendi sesini takip etti. 07’de Yankıcı’yı gördükten sonra panelden ve kameradan çıkıp dört saniye bekle.",
	"crown":"Taç Sakini ışığı gördü. İç ışığı ve el fenerini söndürüp üç saniye bekle.",
	"fence":"Teller yırtıldı. Batıdaki örümceği durdurmak için panelden tellere elektrik ver.",
	"pit":"Örümcek kapağı geçti. 04’te onu kapağın üstünde gör, sonra tuzağı aç.",
	"fast":"Koşucu merdivene ulaştı. ANA kapıyı kapat veya tünelde saklan.",
	"slow":"Sürüngen kavşaktan geçti. A’yı kapat, geri çekildiğini duyunca B’yi, ardından C’yi kapat.",
	"soldier":"Ele geçirilen er kilidi içeriden açtı. 02’deki sırt numarasını panelden seç.",
	"birds":"Sürü röleyi ele geçirdi. Sinyal kesiciyi çalıştırarak kuşları serbest bırak.",
	"apex":"Kulübedeki varlığını fark etti. Üç perdeyi çek, ışıkları söndür ve altı saniye kıpırdama.",
	"fight":"Askerler ateş açtı. İlk sıranın arkasında yüzlercesi vardı. Son er de sustu. Kışla ve 4 numaralı mevzi yok edildi. Sağ kalan yok.",
	"escape":"Çıkış emri koğuşlara ulaştı. İlk asker daha kapıya varamadan hat sustu. Kışla yerle bir edildi. Seninle birlikte herkes öldü."
}
