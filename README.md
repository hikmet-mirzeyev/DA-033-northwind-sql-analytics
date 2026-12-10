# Northwind SQL Analytics

SQL ilə Northwind verilənlər bazası üzərində analitik sorğular: CTE, window funksiyaları və rekursiv CTE.

## Məzmun
Bütün sorğular `DA-033_sql_analytics.sql` faylındadır:

| Hissə | Mövzu |
|---|---|
| 1 | SQLite versiyası, gəlir düsturu |
| 2 | CTE (3 CTE, biri digərinin üzərində) |
| 3 | GROUP BY və OVER fərqi |
| 4 | ROW_NUMBER, RANK, DENSE_RANK (kateqoriya, ölkə, işçi üzrə) |
| 5 | LAG: ay-üstü-ay dəyişmə, müştəri alış intervalı |
| 6 | Yığılan cəm, 3 aylıq hərəkətli ortalama |
| 7 | NTILE(4), Pareto analizi |
| 8 | Rekursiv CTE: işçi iyerarxiyası |
| 9 | Tapıntılar |

## Gəlir düsturu
`gelir = UnitPrice * Quantity * (1 - Discount)` ([Order Details] cədvəlində).

## Alətlər
- SQLite 3.46, DB Browser for SQLite
- Verilənlər bazası: Northwind (SQLite versiyası). Baza fayl ölçüsünə görə bu repoda yoxdur.

## Əsas tapıntılar
- [Tapıntı 1-i bir cümlə ilə]
- [Tapıntı 2-ni bir cümlə ilə]
- [Tapıntı 3-ü bir cümlə ilə]
