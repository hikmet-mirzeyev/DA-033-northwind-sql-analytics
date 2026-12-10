-- DA-033: Qabaqcıl SQL — CTE və Window Funksiyaları ilə Satış Analitikası
-- Gəlir = vahid qiymət × miqdar × (1 − endirim)

-- Hissə 1: Hazırlıq
SELECT sqlite_version();

SELECT ROUND(SUM(UnitPrice * Quantity * (1 - Discount)), 2) AS umumi_gelir
FROM [Order Details];


-- Hissə 2: CTE
-- CTE (WITH) nədir, subquery-dən fərqi nədir, niyə mürəkkəb sorğunu hissələrə bölmək oxunaqlılığı artırır?
-- CTE (Common Table Expression) sorğunun əvvəlində WITH sözü ilə yazılan müvəqqəti nəticə cədvəlidir və cədvələ ad vermək olur. Daha sonra həmin adı dəfələrcə istifadəc etmək mümkündür. 
-- amma sorğu zamanı işliyir və bazada heçnə saxlamır. Cədvəllərini yuxardan aşağıya doğru oxuyur. Bir CTE-nin daxilində Başqa CTE çağırmaq mümkündür. Başqa CTE yazarakən əvvəlki CTE-ni yenidən yazmaq lazımdır
-- Subquery From ilə işlənir ad vermək olmur yalnız ləqəb kimi istifadə etmək olur. İç içə yazmaq çətin olur.
-- Hissələrə bölərkən ayrıca cədvəllər yaratmaq daha aydın olur və müvəqqəti yaradılan cədvəllərin üzərində işləmək daha oxunaqlıdır


-- Hər sifarişin ümumi gəlirini hesablayan CTE
WITH sifaris_gelir AS (
	SELECT OrderID,
		SUM(UnitPrice * Quantity * (1 - Discount)) AS gelir
	FROM [Order Details]
	Group By OrderID
)
SELECT o.OrderID,
       o.CustomerID,
       o.OrderDate,
       ROUND(sg.gelir, 2) AS gelir
FROM sifaris_gelir sg
JOIN Orders o ON o.OrderID = sg.OrderID
ORDER BY o.OrderID
LIMIT 5;

-- Hər ayın ümumi gəlirini və sifariş sayını hesablayan CTE (birinci CTE üzərində qurulmuş)
WITH sifaris_gelir AS (
    SELECT OrderID,
           SUM(UnitPrice * Quantity * (1 - Discount)) AS gelir
    FROM [Order Details]
    GROUP BY OrderID
),
ayliq_gelir AS (
    SELECT strftime('%Y-%m', o.OrderDate) AS ay,
           COUNT(*)                       AS sifaris_sayi,
           SUM(sg.gelir)                  AS gelir
    FROM sifaris_gelir sg
    JOIN Orders o ON o.OrderID = sg.OrderID
    GROUP BY strftime('%Y-%m', o.OrderDate)
)
SELECT ay,
       sifaris_sayi,
       ROUND(gelir, 2) AS gelir
FROM ayliq_gelir
ORDER BY ay
LIMIT 4;

-- Hər müştərinin ümumi gəlirini hesablayan CTE
WITH sifaris_gelir AS (
    SELECT OrderID,
           SUM(UnitPrice * Quantity * (1 - Discount)) AS gelir
    FROM [Order Details]
    GROUP BY OrderID
),
musteri_gelir AS (
    SELECT o.CustomerID,
           COUNT(*) AS sifaris_sayi,
           SUM(sg.gelir) AS gelir
    FROM sifaris_gelir sg
    JOIN Orders o ON o.OrderID = sg.OrderID
    GROUP BY o.CustomerID
)
SELECT CustomerID,
       sifaris_sayi,
       ROUND(gelir, 2) AS gelir
FROM musteri_gelir
ORDER BY gelir DESC
LIMIT 3;

-- İki CTE-ni birləşdirən bir sorğu (hər müştərinin gəliri və onun ölkəsinin ortalama müştəri gəliri)
WITH sifaris_gelir AS (
    SELECT OrderID,
           SUM(UnitPrice * Quantity * (1 - Discount)) AS gelir
    FROM [Order Details]
    GROUP BY OrderID
),
musteri_gelir AS (
    SELECT o.CustomerID,
           SUM(sg.gelir) AS gelir
    FROM sifaris_gelir sg
    JOIN Orders o ON o.OrderID = sg.OrderID
    GROUP BY o.CustomerID
),
olke_orta AS (
    SELECT COALESCE(c.Country, 'olke_biilnmir') AS olke,
           COUNT(*) AS musteri_sayi,
           AVG(mg.gelir) AS orta_gelir
    FROM musteri_gelir mg
    JOIN Customers c ON c.CustomerID = mg.CustomerID
    GROUP BY COALESCE(c.Country, 'olke_biilnmir')
)
SELECT c.CompanyName AS musteri,
       COALESCE(c.Country, 'olke_biilnmir') AS olke,
       ROUND(mg.gelir, 2) AS musteri_gelir,
       ROUND(oo.orta_gelir, 2) AS olke_orta_gelir,
       ROUND(mg.gelir - oo.orta_gelir, 2) AS ferq
FROM musteri_gelir mg
JOIN Customers c  ON c.CustomerID = mg.CustomerID
JOIN olke_orta oo ON oo.olke = COALESCE(c.Country, 'olke_biilnmir')
ORDER BY olke, mg.gelir DESC
LIMIT 6;

-- Hissə 3: Window Funksiyaları Anlayışı
-- GROUP BY ilə OVER (...) arasında əsas fərq nədir? 
-- GROUP BY-da bütün nəticələr bir sətirə sığdırılır. Tutaqkı sirarişlər üzrə nəticələr bilmək istəsək ayrı ayrı məlumatları əldə etmək olmur. Burada sətir azalır, məlumatlar itir
-- OVER-də hər məsələn sirarişlər öz xanalarında qalır ən sonda isə group by ilə olan nəticələr sən sətrin sonunda görünür. sətirlər dəyişmir, məlumatlar qalır

-- PARTITION BY və ORDER BY window daxilində nə edir? 
-- PARTITION BY hesablamanı qruplar üzrə aparır. GROUP BY ilə eyni nəticəni gətiri amma sətirləri saxlıyır
-- Nümunə hər sifarişin yanında müştərinin ümumi gəlirini göstərək
WITH sifaris_gelir AS (
    SELECT OrderID,
           SUM(UnitPrice * Quantity * (1 - Discount)) AS gelir
    FROM [Order Details]
    GROUP BY OrderID
)
SELECT o.OrderID,
       o.CustomerID,
       ROUND(sg.gelir, 2) AS sifaris_gelir,
       ROUND(SUM(sg.gelir) OVER (PARTITION BY o.CustomerID), 2)  AS musteri_cemi
FROM sifaris_gelir sg
JOIN Orders o ON o.OrderID = sg.OrderID
WHERE o.CustomerID = 'ALFKI'
ORDER BY o.OrderID
LIMIT 5;

-- Hissə 4: Sıralama
-- ROW_NUMBER, RANK və DENSE_RANK fərqini izahı 
-- ROW_NUMBER, RANK və DENSE_RANK hər üçü nəticələri sıralamaq üçün istifadə edilir amma əsas fərqləri odurki
-- ROW_NUMBER Hər sıralamaya ayrı nömrə verir nəticələr eyni olsada
-- RANK Bərabər olanlara eyni sıra nömrəsi verir sonra gələn bəticədə isə sıralamanı keçir
-- DENSE_RANK Bərabər olanlara eyni sıra nömrəsi verir sonra gələn bəticədə isə sıralamanı davam etdirir

-- bərabər dəyərləri olan bir nümunə
SELECT ProductName,
       UnitPrice,
       ROW_NUMBER() OVER (ORDER BY UnitPrice DESC) AS row_number,
       RANK() OVER (ORDER BY UnitPrice DESC) AS rank,
       DENSE_RANK() OVER (ORDER BY UnitPrice DESC) AS dense_rank
FROM Products
ORDER BY UnitPrice DESC, ProductName
LIMIT 12;

-- Hər kateqoriyada gəlirə görə ilk 3 məhsul
WITH mehsul_gelir AS (
    SELECT p.ProductID,
           p.ProductName,
           c.CategoryName,
           SUM(od.UnitPrice * od.Quantity * (1 - od.Discount)) AS gelir
    FROM [Order Details] od
    JOIN Products p ON p.ProductID  = od.ProductID
    JOIN Categories c ON c.CategoryID = p.CategoryID
    GROUP BY p.ProductID, p.ProductName, c.CategoryName
),
siralanmis AS (
    SELECT CategoryName,
           ProductName,
           gelir,
           ROW_NUMBER() OVER (
               PARTITION BY CategoryName
               ORDER BY gelir DESC
           ) AS sira
    FROM mehsul_gelir
)
SELECT CategoryName,
       sira,
       ProductName,
       ROUND(gelir, 2) AS gelir
FROM siralanmis
WHERE sira <= 3
ORDER BY CategoryName, sira;

-- Hər ölkədə ən çox xərcləyən müştəri
WITH sifaris_gelir AS (
    SELECT OrderID,
           SUM(UnitPrice * Quantity * (1 - Discount)) AS gelir
    FROM [Order Details]
    GROUP BY OrderID
),
musteri_gelir AS (
    SELECT c.CustomerID,
           c.CompanyName,
           COALESCE(c.Country, 'Naməlum') AS olke,
           SUM(sg.gelir)                  AS gelir
    FROM sifaris_gelir sg
    JOIN Orders    o ON o.OrderID    = sg.OrderID
    JOIN Customers c ON c.CustomerID = o.CustomerID
    GROUP BY c.CustomerID, c.CompanyName, COALESCE(c.Country, 'Naməlum')
),
siralanmis AS (
    SELECT olke,
           CompanyName,
           gelir,
           ROW_NUMBER() OVER (
               PARTITION BY olke
               ORDER BY gelir DESC
           ) AS sira
    FROM musteri_gelir
)
SELECT olke,
       CompanyName AS musteri,
       ROUND(gelir, 2) AS gelir
FROM siralanmis
WHERE sira = 1
ORDER BY olke;

-- Hər işçinin satdığı ən böyük sifariş
WITH sifaris_gelir AS (
    SELECT OrderID,
           SUM(UnitPrice * Quantity * (1 - Discount)) AS gelir
    FROM [Order Details]
    GROUP BY OrderID
),
isci_sifaris AS (
    SELECT e.EmployeeID,
           e.FirstName || ' ' || e.LastName AS isci,
           o.OrderID,
           o.CustomerID,
           o.OrderDate,
           sg.gelir
    FROM sifaris_gelir sg
    JOIN Orders    o ON o.OrderID    = sg.OrderID
    JOIN Employees e ON e.EmployeeID = o.EmployeeID
),
siralanmis AS (
    SELECT isci, OrderID, CustomerID, OrderDate, gelir,
           ROW_NUMBER() OVER (
               PARTITION BY EmployeeID
               ORDER BY gelir DESC
           ) AS sira
    FROM isci_sifaris
)
SELECT isci,
       OrderID,
       CustomerID,
       OrderDate,
       ROUND(gelir, 2) AS gelir
FROM siralanmis
WHERE sira = 1
ORDER BY isci;

-- Hissə 5: Zaman Müqayisəsi (LAG, LEAD)
-- LAG və LEAD nədir? hər ikisi Window funksiyasıdır və qonşu sətirə baxır
-- LAG(sütun) Əvvəlki sətrin dəyərinə baxır
-- LEAD(sütun) Sonrakı sətrin dəyərinə baxır

-- Hər ayın gəliri, əvvəlki ayın gəliri və ay-üstü-ay dəyişmə faizi (ilk ay üçün dəyərin niyə boş çıxdığını izah et)
-- Ay-üstü-ay -> dəyişmə % = (bu ay − əvvəlki ay) / əvvəlki ay × 100
WITH sifaris_gelir AS (
    SELECT OrderID,
           SUM(UnitPrice * Quantity * (1 - Discount)) AS gelir
    FROM [Order Details]
    GROUP BY OrderID
),
ayliq_gelir AS (
    SELECT strftime('%Y-%m', o.OrderDate) AS ay,
           SUM(sg.gelir)                  AS gelir
    FROM sifaris_gelir sg
    JOIN Orders o ON o.OrderID = sg.OrderID
    GROUP BY strftime('%Y-%m', o.OrderDate)
)
SELECT ay,
       ROUND(gelir, 2)                                   AS gelir,
       ROUND(LAG(gelir) OVER (ORDER BY ay), 2)           AS evvelki_ay_gelir,
       ROUND(100.0 * (gelir - LAG(gelir) OVER (ORDER BY ay))
             / LAG(gelir) OVER (ORDER BY ay), 2)         AS deyisme_faiz
FROM ayliq_gelir
ORDER BY ay;
-- İlk ay olan 2012-07-dən əvvəl heç bir ay yoxdur. LAG funksiyası bir sətir tapmadığı üçün NULL qaytarır. NULL ilə hesablama da NULL verdiyi üçün dəyişmə faizi NULL olaraq qalır.

-- Hər müştərinin hər sifarişi üçün əvvəlki sifarişdən neçə gün keçdiyi
WITH sifaris_tarix AS (
    SELECT CustomerID,
           OrderID,
           date(OrderDate) AS sifaris_tarixi,
           LAG(date(OrderDate)) OVER (
               PARTITION BY CustomerID
               ORDER BY OrderDate, OrderID
           ) AS evvelki_tarix
    FROM Orders
)
SELECT CustomerID,
       OrderID,
       sifaris_tarixi,
       evvelki_tarix,
       CAST(julianday(sifaris_tarixi) - julianday(evvelki_tarix) AS INTEGER) AS gun_ferqi
FROM sifaris_tarix
ORDER BY CustomerID, sifaris_tarixi, OrderID;

-- Müştərilərin təkrar alış intervalının ortalaması (gün ilə). Ən sadiq 5 müştəri hansılardır?
WITH sifaris_tarix AS (
    SELECT CustomerID,
           OrderID,
           date(OrderDate) AS sifaris_tarixi,
           LAG(date(OrderDate)) OVER (
               PARTITION BY CustomerID
               ORDER BY OrderDate, OrderID
           ) AS evvelki_tarix
    FROM Orders
),
aralik AS (
    SELECT CustomerID,
           CAST(julianday(sifaris_tarixi) - julianday(evvelki_tarix) AS INTEGER) AS gun_ferqi
    FROM sifaris_tarix
    WHERE evvelki_tarix IS NOT NULL
)
SELECT a.CustomerID,
       c.CompanyName,
       COUNT(*) + 1 AS sifaris_sayi,
       ROUND(AVG(a.gun_ferqi), 2) AS orta_aralik_gun
FROM aralik a
JOIN Customers c ON c.CustomerID = a.CustomerID
GROUP BY a.CustomerID, c.CompanyName
ORDER BY orta_aralik_gun ASC, a.CustomerID
LIMIT 5;

-- Hissə 6: Yığılan Cəm və Hərəkətli Ortalama
-- Aylıq gəlirin yığılan cəmi (running total) hər il üçün ayrıca
WITH sifaris_gelir AS (
    SELECT OrderID,
           SUM(UnitPrice * Quantity * (1 - Discount)) AS gelir
    FROM [Order Details]
    GROUP BY OrderID
),
ayliq_gelir AS (
    SELECT strftime('%Y', o.OrderDate) AS il,
           strftime('%Y-%m', o.OrderDate) AS ay,
           SUM(sg.gelir) AS gelir
    FROM sifaris_gelir sg
    JOIN Orders o ON o.OrderID = sg.OrderID
    GROUP BY strftime('%Y', o.OrderDate), strftime('%Y-%m', o.OrderDate)
)
SELECT il,
       ay,
       ROUND(gelir, 2) AS gelir,
       ROUND(SUM(gelir) OVER (
                 PARTITION BY il
                 ORDER BY ay
                 ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
             ), 2) AS yigilan_cem
FROM ayliq_gelir
ORDER BY ay;

-- 3 aylıq hərəkətli ortalama
WITH sifaris_gelir AS (
    SELECT OrderID,
           SUM(UnitPrice * Quantity * (1 - Discount)) AS gelir
    FROM [Order Details]
    GROUP BY OrderID
),
ayliq_gelir AS (
    SELECT strftime('%Y-%m', o.OrderDate) AS ay,
           SUM(sg.gelir) AS gelir
    FROM sifaris_gelir sg
    JOIN Orders o ON o.OrderID = sg.OrderID
    GROUP BY strftime('%Y-%m', o.OrderDate)
)
SELECT ay,
       ROUND(gelir, 2) AS gelir,
       ROUND(AVG(gelir) OVER (
                 ORDER BY ay
                 ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
             ), 2) AS hereketli_orta_3ay,
       COUNT(*) OVER (
           ORDER BY ay
           ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
       ) AS ay_sayi
FROM ayliq_gelir
ORDER BY ay;

-- ROWS BETWEEN ifadəsinin nə etdiyini izah et
-- Sətirlər arasında sərhədi müəyyən edir və hansı sətirdən hesablamağa başlayacağını müəyyən edir

-- İlk ay və ikinci ay üçün hərəkətli ortalamanın niyə təhrif oluna biləcəyini bir cümlə ilə yaz
-- lk ayda  1 ay, ikinci ayda isə cəmi 2 ay var, yəni 3 aylıq bir prosesi göstərmie ortalama tapanda 3-ə yox 2-ə bölür. buna görə təhrif olunma baş verir

-- Hissə 7: Seqmentləşdirmə və Pareto
-- NTILE(4) ilə müştəriləri gəlirə görə 4 qrupa böl. Hər qrup üçün müştəri sayını, ümumi gəliri və gəlirdəki faiz payını göstər

WITH sifaris_gelir AS (
    SELECT OrderID,
           SUM(UnitPrice * Quantity * (1 - Discount)) AS gelir
    FROM [Order Details]
    GROUP BY OrderID
),
musteri_gelir AS (
    SELECT o.CustomerID,
           SUM(sg.gelir) AS gelir
    FROM sifaris_gelir sg
    JOIN Orders o ON o.OrderID = sg.OrderID
    GROUP BY o.CustomerID
),
qruplanmis AS (
    SELECT CustomerID,
           gelir,
           NTILE(4) OVER (ORDER BY gelir DESC) AS qrup
    FROM musteri_gelir
)
SELECT qrup,
       COUNT(*) AS musteri_sayi,
       ROUND(MIN(gelir), 2) AS min_gelir,
       ROUND(MAX(gelir), 2) AS maks_gelir,
       ROUND(SUM(gelir), 2) AS qrup_gelir,
       ROUND(100.0 * SUM(gelir) / SUM(SUM(gelir)) OVER (), 2) AS gelir_payi_faiz
FROM qruplanmis
GROUP BY qrup
ORDER BY qrup;

-- Pareto analizi: müştəriləri gəlirə görə azalan sırala, yığılan faiz payını hesabla. Gəlirin 80%-ni neçə müştəri verir? 
WITH sifaris_gelir AS (
    SELECT OrderID,
           SUM(UnitPrice * Quantity * (1 - Discount)) AS gelir
    FROM [Order Details]
    GROUP BY OrderID
),
musteri_gelir AS (
    SELECT o.CustomerID,
           SUM(sg.gelir) AS gelir
    FROM sifaris_gelir sg
    JOIN Orders o ON o.OrderID = sg.OrderID
    GROUP BY o.CustomerID
),
pareto AS (
    SELECT CustomerID,
           gelir,
           ROW_NUMBER() OVER (ORDER BY gelir DESC) AS sira,
           SUM(gelir) OVER (
               ORDER BY gelir DESC
               ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
           ) AS yigilan_gelir,
           SUM(gelir) OVER () AS umumi_gelir
    FROM musteri_gelir
)
SELECT sira,
       CustomerID,
       ROUND(gelir, 2)                              AS gelir,
       ROUND(100.0 * yigilan_gelir / umumi_gelir, 2) AS yigilan_faiz
FROM pareto
ORDER BY sira
LIMIT 5;

-- Bu, müştərilərin neçə faizidir? "80/20 qaydası" bu dataset-də doğrudurmu?
WITH sifaris_gelir AS (
    SELECT OrderID,
           SUM(UnitPrice * Quantity * (1 - Discount)) AS gelir
    FROM [Order Details]
    GROUP BY OrderID
),
musteri_gelir AS (
    SELECT o.CustomerID,
           SUM(sg.gelir) AS gelir
    FROM sifaris_gelir sg
    JOIN Orders o ON o.OrderID = sg.OrderID
    GROUP BY o.CustomerID
),
pareto AS (
    SELECT CustomerID,
           gelir,
           ROW_NUMBER() OVER (ORDER BY gelir DESC) AS sira,
           SUM(gelir) OVER (
               ORDER BY gelir DESC
               ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
           ) AS yigilan_gelir,
           SUM(gelir) OVER () AS umumi_gelir
    FROM musteri_gelir
)
SELECT MIN(sira) AS musteri_sayi_80faiz,
       (SELECT COUNT(*) FROM musteri_gelir) AS umumi_musteri_sayi,
       ROUND(100.0 * MIN(sira) / (SELECT COUNT(*) FROM musteri_gelir), 2) AS musteri_faiz
FROM (
    SELECT sira,
           100.0 * yigilan_gelir / umumi_gelir AS yigilan_faiz
    FROM pareto
)
WHERE yigilan_faiz >= 80;

-- Pareto 20/80 qaydasına görə müştərilərin 20%-i gəlirin 80%-ni verməlidir. Yığılan faizin cədvəl üzrə ilk 80%-ə çatdığı sətri tapırıq. Nəticəyə görə bu sətir 73-dür. 
-- Ümumi müştəri sayı 93 olduğuna görə 78.49 faiz müştəri gəlirin 80 faizinnən çoxunu verir. Buna görə 20/80 faiz nisbəti düz gəlmir


-- Hissə 8: Rekursiv CTE (çətin hissə)
WITH RECURSIVE ierarxiya AS (
-- Başlanğıc hissə (anchor)
    SELECT EmployeeID,
           FirstName || ' ' || LastName AS isci,
           Title,
           ReportsTo,
           0 AS seviyye,
           FirstName || ' ' || LastName AS zencir
    FROM Employees
    WHERE ReportsTo IS NULL

    UNION ALL

-- Rekursiv hissə
    SELECT e.EmployeeID,
           e.FirstName || ' ' || e.LastName,
           e.Title,
           e.ReportsTo,
           i.seviyye + 1,
           i.zencir || ' > ' || e.FirstName || ' ' || e.LastName
    FROM Employees e
    JOIN ierarxiya i ON e.ReportsTo = i.EmployeeID
)
SELECT EmployeeID,
       isci,
       Title,
       seviyye,
       zencir
FROM ierarxiya
ORDER BY seviyye, EmployeeID;

-- Rekursiv CTE-nin iki hissəsini (başlanğıc və rekursiv hissə) öz sözlərinlə izah et. 
-- Başlanğıc hissə odurki şirkətdən ən böyük şəxs  müdür olaraq hansıdır onu tapmalıyıq. buda hər zaman 0 ilə göstərilməsi daha yaxşıdırki 0 başlanğıcdır. 
-- rekurtsiv hissə isə daha sonra başlanğıc səviyyədən aşağı doğru tabeçiliyə qədər gedir  nə vaxtki işçi siyahısı sonlanır

-- Bu hissə çətin gələrsə nə çətinlik çəkdiyini hesabatda qeyd et, bu da qiymətləndirilir.
-- JOIN ierarxiya i ON e.ReportsTo = i.EmployeeID sətri çətin idi. açığı bu hissəni Sİ ilə işlədim çünki tam aydın olmadı. Hər kodu ayrı ayrı yoxladım sonda məntiqi başa düşdüm


-- Hissə 9: Tapıntılar

-- Tapıntı 1: Gəlir müştərilər arasında bərabər paylanıb (Pareto qaydası işləmir)
--   Rəqəm: 93 müştərinin 73-ü (78.49%) gəlirin 80%-ni verir. Ən yaxşı 18 müştəri (19.35%) cəmi 21.93% gəlir gətirir.
--   Biznes izahı: Şirkət bir neçə böyük müştəridən asılı deyil. Bir müştərinin itməsi gəlirə ciddi zərbə vurmur. Eyni zamanda "VIP müştərilərə fokus" strategiyası burada az effektli olar, çünki müştərilərin gəlir səviyyələri bir-birinə yaxındır.
--   Tövsiyə: Resursları dar VIP qrupuna yox, bütün müştəri bazasının saxlanmasına ümumi sadiqlik və xidmət keyfiyyəti) yönəltmək. Gəlirin artması üçün mövcud müştərilərin alış həcmini artırmaq və yeni müştəri cəlb etmək.

-- Tapıntı 2: Bir məhsuldan asılılıq
--   Rəqəm: Côte de Blaye 53.27 milyon gəlir gətirir: ümumi gəlirin 11.88%-i və Beverages kateqoriyasının 57.8%-i. Kateqoriyada 2-ci məhsul (Ipoh Coffee) cəmi 9.33 milyondur.
--   Biznes izahı: 77 məhsuldan biri gəlirin təxminən doqquzda birini verir. Bu məhsulun təchizatında, qiymətində və ya tələbində problem olsa, şirkətin gəliri birbaşa zərər görər (konsentrasiya riski). Beverages-in uğuru faktiki olaraq bir məhsulun uğurudur.
--   Tövsiyə: Bu məhsulun stokunu və təchizat zəncirini xüsusi nəzarətdə saxlamaq, ehtiyat təchizatçı tapmaq, eyni zamanda kateqoriyada digər məhsulları (məsələn Ipoh Coffee) təbliğ edib asılılığı azaltmaq.

-- Tapıntı 3: Ən sadiq müştərilər həm də ən çox gəlir gətirənlərdir
--   Rəqəm: Ən sadiq 5 müştərinin alışları arasındakı orta fasilə 19.5–20.4 gündür, bütün müştərilər üzrə orta isə təxminən 23.5 gündür. B's Beverages (BSBEV) ən sadiq müştəri (19.52 gün) və eyni zamanda ən yüksək gəlirli müştəridir (6.15 milyon, 210 sifariş).
--   Biznes izahı: Sifarişləri tez-tez verən müştərilər ümumi gəlirə də daha çox töhfə verir. Yəni alış tezliyi gəlirin güclü göstəricisidir. Tezliyin azalması müştərinin itirilməsinin erkən siqnalı ola bilər.
--   Tövsiyə: Müştərinin alış tezliyini aylıq izləmək (5.2-dəki gün fərqi sorğusu ilə), fasilə normadan (məsələn 23.5 gündən) xeyli uzananda satış menecerinin müştəri ilə əlaqə saxlamasını təşkil etmək.

-- Tapıntı 4: Gəlir illər üzrə böyümür
--   Rəqəm: Tam illərdə gəlir 38–41 milyon arasında dayanır. 2013-də 38.63 milyon, 2022-də 39.74 milyon, yəni 9 ildə cəmi +2.9%. (2023 yalnız oktyabra qədərdir, müqayisəyə daxil edilməyib.)
--   Biznes izahı: Şirkət sabit, lakin durğun bazardadır. Müştəri sayı sabitdir (93) və hər müştəri eyni səviyyədə alış-veriş edir, deməli mövcud bazadan əlavə gəlir çıxmır.
--   Tövsiyə: Böyümə üçün ya yeni müştəri/bazar cəlb etmək, ya da mövcud müştərilərə daha çox məhsul satmaq (cross-sell) strategiyası hazırlamaq.