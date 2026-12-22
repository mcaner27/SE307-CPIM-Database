/* =====================================================================================
   SE 307 Database Management Systems - Term Project Part 2
   File    : 02_seed_data.sql
   Purpose : Fills the CPIM database with a synthetic, referentially sound dataset.
   Run     : after 01_schema.ddl, against the same SQL Server instance.

   * Re-runnable: section 0 removes existing rows first. Everything runs in ONE transaction;
     if any statement fails, nothing is saved (SET XACT_ABORT ON).
   * All triggers stay enabled, so every row also passes the cross-row business rules.
   * Proposals follow their real life cycle: inserted as Pending_Review, reviewed, approved,
     opened for bidding and finally allocated with UPDATE statements.
   * People, companies and e-mail domains are fictional (.example is a reserved domain).
   * The file is UTF-8 with BOM (Turkish characters). The data describes 22 December 2026.

   MANDATORY EDGE CASES (search for the tag, e.g. "EDGE CASE 1")
     1. Project with zero bids                : proposal 11
     2. Team that lost its top-3 choices and
        was assigned manually                 : team 9 (Orbit), proposal 10
     3. Advisor at maximum capacity           : faculty 12 (2 of 2) and faculty 14 (1 of 1)
        Advisors with zero assigned teams     : faculty 11, 15, 16, 19, 20
     4. Late submission with a penalty        : submissions 8 (2 days), 12 (1 day), 28 (1 day)
     5. "High Risk" project                   : proposal 8 / team 7 (Pulse), Red flag in Milestone 2
   ===================================================================================== */
USE CPIM;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;   -- required because some tables have filtered indexes
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

BEGIN TRANSACTION;

/* -------------------------------------------------------------------------------------
   0. RESET (children first; students before terms, because the two tables reference each other)
   ---------------------------------------------------------------------------------- */
DELETE FROM dbo.Student_Multiplier;
DELETE FROM dbo.Evaluation_Score;
DELETE FROM dbo.Evaluation;
DELETE FROM dbo.Submission_File;
DELETE FROM dbo.Submission;
DELETE FROM dbo.Rubric_Criterion;
DELETE FROM dbo.Milestone;
DELETE FROM dbo.Project_Bid;
DELETE FROM dbo.Project_Liaison;
DELETE FROM dbo.Proposal_Review;
DELETE FROM dbo.Proposal_Skill;
DELETE FROM dbo.Proposal_Revision;
DELETE FROM dbo.Project_Proposal;
DELETE FROM dbo.Team_Membership;
DELETE FROM dbo.Team;
DELETE FROM dbo.Student_Skill;
DELETE FROM dbo.Skill;
DELETE FROM dbo.[User] WHERE user_role = 'Student';
DELETE FROM dbo.Academic_Term;
DELETE FROM dbo.[User];
DELETE FROM dbo.Company;

/* -------------------------------------------------------------------------------------
   1. COMPANIES (7 sponsors, 4 sponsorship tiers)
   ---------------------------------------------------------------------------------- */
SET IDENTITY_INSERT dbo.Company ON;
INSERT INTO dbo.Company
    (company_id, legal_name, business_reg_no, hq_address, web_domain, sponsorship_tier)
VALUES
    (1, N'Norvita Telekom A.Ş.',                     'TR-3401-558210', N'Büyükdere Cad. No: 112, Şişli / İstanbul',  'norvita-telekom.example', 'Platinum'),
    (2, N'Kestrel Savunma Sistemleri A.Ş.',          'TR-0602-771934', N'Teknokent Bulvarı No: 8, Çankaya / Ankara', 'kestrel-savunma.example', 'Platinum'),
    (3, N'Finzora Ödeme Teknolojileri A.Ş.',         'TR-3403-420117', N'Finans Cad. No: 27, Ataşehir / İstanbul',   'finzora.example',         'Gold'),
    (4, N'Lojivo Lojistik Yazılımları A.Ş.',         'TR-4104-385562', N'Liman Yolu No: 45, Gebze / Kocaeli',        'lojivo.example',          'Gold'),
    (5, N'MediLyra Sağlık Teknolojileri Ltd. Şti.',  'TR-3505-906643', N'Bilim Sok. No: 3, Bornova / İzmir',         'medilyra.example',        'Startup'),
    (6, N'AgroPusula Tarım Teknolojileri Ltd. Şti.', 'TR-4206-118275', N'Ova Cad. No: 60, Selçuklu / Konya',         'agropusula.example',      'Startup'),
    (7, N'Dijital Erişim Derneği',                   'TR-3407-203358', N'Moda Cad. No: 19, Kadıköy / İstanbul',      'dijitalerisim.example',   'Non-Profit');
SET IDENTITY_INSERT dbo.Company OFF;

/* -------------------------------------------------------------------------------------
   2. COURSE ADMINISTRATORS, FACULTY MEMBERS AND INDUSTRY LIAISONS
   (2 administrators, 10 faculty members from 3 departments, 10 liaisons)
   ---------------------------------------------------------------------------------- */
-- Course administrators
SET IDENTITY_INSERT dbo.[User] ON;
INSERT INTO dbo.[User]
    (user_id, full_name, email, password_hash, user_role)
VALUES
    (1, N'Gülay Tanrıverdi', 'gulay.tanriverdi@cpim-university.example', '$2b$12$Em5yN2/BwjszQCTqj8aggALBjkMIhjlVVXfKNAuG4B01T7xFnyfb0', 'Course_Admin'),
    (2, N'Murat Özbek',      'murat.ozbek@cpim-university.example',      '$2b$12$yweVlFLagRkhKcwn5XTOztbISZoh2F/YMyfz9u1hzfPQJ509DWf/8', 'Course_Admin');
SET IDENTITY_INSERT dbo.[User] OFF;

-- Faculty members (is_coordinator = 1: Course Coordinator).
-- EDGE CASE 3: 12 and 14 end up at maximum capacity; 11, 15, 16, 19 and 20 advise no team this year.
SET IDENTITY_INSERT dbo.[User] ON;
INSERT INTO dbo.[User]
    (user_id, full_name, email, password_hash, user_role, department, advising_capacity, is_coordinator)
VALUES
    (11, N'Nermin Aksoy',  'nermin.aksoy@cpim-university.example',  '$2b$12$yA7IPdm2mHbXSvczfbRPO1JblqlI6Q5yaThvv6nFcT7wiK5K0o2.K', 'Faculty', 'Software Engineering',                   2, 1),
    (12, N'Levent Karaca', 'levent.karaca@cpim-university.example', '$2b$12$w/tft..xfwzfMnOtYd3oimV4f.Dm/BqfYcT7uNtXE92ODgmcACRgd', 'Faculty', 'Software Engineering',                   2, 0),
    (13, N'Selin Uçar',    'selin.ucar@cpim-university.example',    '$2b$12$43PrW4qFq5tFOdCTvx1wE3/wgEtJWG1R2SZ2ly8uXH2yzSHyc95lN', 'Faculty', 'Software Engineering',                   3, 0),
    (14, N'Hakan Tezel',   'hakan.tezel@cpim-university.example',   '$2b$12$UVO.OGG.2SqbomD49kkgtSXyuzIkksondypDa4curp5naY5bejZaQ', 'Faculty', 'Software Engineering',                   1, 0),
    (15, N'Pelin Gürsoy',  'pelin.gursoy@cpim-university.example',  '$2b$12$Ad.ilZ/bm8A/6xMViUN8RT/W/PbjDbblnb9MOURR7lpgvTDHZGuHB', 'Faculty', 'Software Engineering',                   2, 0),
    (16, N'Orhan Yalçın',  'orhan.yalcin@cpim-university.example',  '$2b$12$61Y9/M6hjH1mwrjBmSO5L.iTI/l63CxJhd9ByRhD.Sl8M/UIirYKo', 'Faculty', 'Computer Engineering',                   2, 1),
    (17, N'Zerrin Aktaş',  'zerrin.aktas@cpim-university.example',  '$2b$12$h9meI666ZwtcsiPqX5/JV0QNN208alXmno2cYY3HQwVabh5FKYo.X', 'Faculty', 'Computer Engineering',                   3, 0),
    (18, N'Cem Bozkurt',   'cem.bozkurt@cpim-university.example',   '$2b$12$e8bQpuT5s3NHSyIkrzuJ1goZ1rQAtkha6LH7OuDK2irdgfBAEgMhZ', 'Faculty', 'Computer Engineering',                   2, 0),
    (19, N'Ebru Şimşek',   'ebru.simsek@cpim-university.example',   '$2b$12$VkXdgFsKn1I2u.m1q3E4PFA13vzG8pHXFTwC8/exLwp5KDkN7aYwo', 'Faculty', 'Computer Engineering',                   2, 0),
    (20, N'Tolga Erdem',   'tolga.erdem@cpim-university.example',   '$2b$12$GJBl3vbVK.YzP87L6VLCOHEo6xqkR2fnLoQ2daShWu6o7BHgc9wpe', 'Faculty', 'Electrical and Electronics Engineering', 1, 0);
SET IDENTITY_INSERT dbo.[User] OFF;

-- Industry liaisons
SET IDENTITY_INSERT dbo.[User] ON;
INSERT INTO dbo.[User]
    (user_id, full_name, email, password_hash, user_role, company_id, job_title)
VALUES
    (31, N'Burak Soylu',   'burak.soylu@norvita-telekom.example',   '$2b$12$CqXEuduU0qYYGiftaUQkiVFTQgBAe4yhGsyiMRLzChJAPQQwEKrqz', 'Industry_Liaison', 1, 'Engineering Director'),
    (32, N'Derya Ilgaz',   'derya.ilgaz@norvita-telekom.example',   '$2b$12$D6Gt5rksf3jzmxBWgLnGGpRIfheEL6HA4YfoAhtcX6YV9SG3PV0eG', 'Industry_Liaison', 1, 'Technical Mentor'),
    (33, N'Serkan Uluç',   'serkan.uluc@kestrel-savunma.example',   '$2b$12$czywgCerGV3B14yVRr30PSHx3ITLbeZACX2YCDouLtnqwZFxJ7w06', 'Industry_Liaison', 2, 'Program Manager'),
    (34, N'Aslı Demirtaş', 'asli.demirtas@kestrel-savunma.example', '$2b$12$CN/E60.jj82qzE/qKen.gkCjZ8fwQmjNvBu1x7Rrc7w7ntBKHi8/P', 'Industry_Liaison', 2, 'Senior Embedded Engineer'),
    (35, N'Okan Bilgin',   'okan.bilgin@finzora.example',           '$2b$12$Rg68s6C7sDgH2tWdxBfGJDORlhCv021z.vQylj6SXohupyl7AcJ3g', 'Industry_Liaison', 3, 'Head of Risk Analytics'),
    (36, N'Nazlı Koral',   'nazli.koral@lojivo.example',            '$2b$12$13WdAZQ74RJv9eiQXV9Tnjvc/z0T/kdkdTgqDR7k3n.t8rpCtMh8G', 'Industry_Liaison', 4, 'Product Owner'),
    (37, N'Emir Tuna',     'emir.tuna@lojivo.example',              '$2b$12$xyCovVfeEtf6BQSPelpERq2Xq1K6ZTMEVulSY0KhjDEIkxZ/jQWKi', 'Industry_Liaison', 4, 'Software Architect'),
    (38, N'Ceyda Alkan',   'ceyda.alkan@medilyra.example',          '$2b$12$qwtT2s9/zWKb47OvW9XGo11ysM/5og9yq.puBNweOUHVuteHtHBYF', 'Industry_Liaison', 5, 'Co-Founder and CTO'),
    (39, N'Yusuf Harman',  'yusuf.harman@agropusula.example',       '$2b$12$ds3dtNMP9BuX1WC.Gfi4s1e8qI36NOIMwC2dA3NnFtktt5l75NRbu', 'Industry_Liaison', 6, 'Field Operations Lead'),
    (40, N'Melis Arıkan',  'melis.arikan@dijitalerisim.example',    '$2b$12$CEkCUtKk3Co.rG.TlDIfgtZcSIulteKaJ27YdDweGkWrJknLDdI6G', 'Industry_Liaison', 7, 'Volunteer Projects Coordinator');
SET IDENTITY_INSERT dbo.[User] OFF;

/* -------------------------------------------------------------------------------------
   3. ACADEMIC TERMS (2 academic years; 2025/26 is historical data)
   ---------------------------------------------------------------------------------- */
SET IDENTITY_INSERT dbo.Academic_Term ON;
INSERT INTO dbo.Academic_Term
    (term_id, academic_year, semester, start_date, end_date, proposal_deadline, bidding_deadline, created_by_admin_id)
VALUES
    (1, '2025/26', 'Fall',   '2025-09-15', '2026-01-16', '2025-09-05 23:59:59', '2025-10-03 23:59:59', 1),
    (2, '2026/27', 'Fall',   '2026-09-14', '2027-01-22', '2026-09-04 23:59:59', '2026-10-02 23:59:59', 1),
    (3, '2026/27', 'Spring', '2027-02-08', '2027-06-11', '2026-12-11 23:59:59', '2027-01-15 23:59:59', 2);
SET IDENTITY_INSERT dbo.Academic_Term OFF;

/* -------------------------------------------------------------------------------------
   4. STUDENTS (43: 7 in 2025/26, 27 in Fall 2026/27, 9 in Spring 2026/27)
   ---------------------------------------------------------------------------------- */
SET IDENTITY_INSERT dbo.[User] ON;
INSERT INTO dbo.[User]
    (user_id, full_name, email, password_hash, user_role, institutional_id, enrolled_term_id, major, cumulative_gpa, graduation_track, skills_summary, portfolio_url)
VALUES
    (101, N'Arda Kılınç',    'arda.kilinc@std.cpim-university.example',    '$2b$12$aXRtxRXV89XM97b3wl5joSmGBgH8cSSC9ABTLJpJY5zwM/6DskwEq', 'Student', 'CPM2022-001', 1, 'Software Engineering', 3.29, 'Data Science',         N'Data Science track; hands-on coursework with Python, SQL, Machine Learning, Data Visualization and Apache Spark.', 'https://portfolio.cpim-university.example/arda.kilinc'),
    (102, N'Beste Yurt',     'beste.yurt@std.cpim-university.example',     '$2b$12$YLT9ar4HF9LbR/rbiKB7ZWOomCJ9ibK6JfEjvk7sLUSJzqfdND5u6', 'Student', 'CPM2022-002', 1, 'Computer Engineering', 2.74, 'Information Security', N'Information Security track; hands-on coursework with Python, Cybersecurity and SQL.', 'https://portfolio.cpim-university.example/beste.yurt'),
    (103, N'Caner Alptekin', 'caner.alptekin@std.cpim-university.example', '$2b$12$xDSjbk3Xnkwl/Tn1ebVNDmCJd6kh7tykg2sEcxcRezDUuXOpH98cz', 'Student', 'CPM2022-003', 1, 'Software Engineering', 3.38, 'Mobile Development',   N'Mobile Development track; hands-on coursework with Flutter, Java and UI/UX Design.', 'https://portfolio.cpim-university.example/caner.alptekin'),
    (104, N'Defne Oral',     'defne.oral@std.cpim-university.example',     '$2b$12$Qgh9Z3x4t1wDHYPzDaiOmXWVKHxBDjKNbIBpgJzkGu2f0VyNYdnd9', 'Student', 'CPM2022-004', 1, 'Software Engineering', 3.10, 'Cloud and DevOps',     N'Cloud and DevOps track; hands-on coursework with Java, Docker, SQL and REST API Design.', NULL),
    (105, N'Efe Sarıkaya',   'efe.sarikaya@std.cpim-university.example',   '$2b$12$t9A9s83/7j4sooePSGtoer.Rz2OyR5yYKE2PjfZR1GYKF5g1hBA1B', 'Student', 'CPM2022-005', 1, 'Computer Engineering', 2.94, 'Embedded Systems',     N'Embedded Systems track; hands-on coursework with Embedded C, Python and MQTT.', 'https://portfolio.cpim-university.example/efe.sarikaya'),
    (106, N'Fulya Ergin',    'fulya.ergin@std.cpim-university.example',    '$2b$12$kZIEtaGAH96oBDvncLzrZyUDl8Hkjm/RW5Ne3F2Q0612bFflW4CPz', 'Student', 'CPM2022-006', 1, 'Software Engineering', 2.28, 'Web Technologies',     N'Web Technologies track; hands-on coursework with JavaScript, React, SQL and REST API Design.', 'https://portfolio.cpim-university.example/fulya.ergin'),
    (107, N'Görkem Atalay',  'gorkem.atalay@std.cpim-university.example',  '$2b$12$f.9VnwPEfJCKkN7d8AbU7W8uqphWKXqjMAaqBzPVY3Kl1k5FEx2i2', 'Student', 'CPM2022-007', 1, 'Computer Engineering', 2.88, 'Web Technologies',     N'Web Technologies track; hands-on coursework with JavaScript, React, SQL and REST API Design.', 'https://portfolio.cpim-university.example/gorkem.atalay'),
    (108, N'Hazal Tunç',     'hazal.tunc@std.cpim-university.example',     '$2b$12$bnZd/MU8.8e8bo2SD/KzchqfhNrRGIFsBNl3PGPtY7KS.WXMmBPaX', 'Student', 'CPM2023-008', 2, 'Software Engineering', 3.27, 'Data Science',         N'Data Science track; hands-on coursework with Python, SQL, Machine Learning, Data Visualization and Java.', NULL),
    (109, N'Ilgın Mercan',   'ilgin.mercan@std.cpim-university.example',   '$2b$12$/lcK.Tk1gKrU4OZUNBvDTGPNzUszk6ZEUSROAw58f2Nyt.UBVYQup', 'Student', 'CPM2023-009', 2, 'Software Engineering', 2.59, 'Information Security', N'Information Security track; hands-on coursework with Python, Cybersecurity and SQL.', 'https://portfolio.cpim-university.example/ilgin.mercan'),
    (110, N'Kaan Özdemir',   'kaan.ozdemir@std.cpim-university.example',   '$2b$12$j3s1/Yau3/onArY2rTl3Vrkbch5xeirtA6QD0z2DgyhIqkS9Ob0wX', 'Student', 'CPM2023-010', 2, 'Computer Engineering', 2.81, 'Mobile Development',   N'Mobile Development track; hands-on coursework with Flutter, Java, UI/UX Design and Kubernetes.', 'https://portfolio.cpim-university.example/kaan.ozdemir'),
    (111, N'Lara Sezgin',    'lara.sezgin@std.cpim-university.example',    '$2b$12$VCLLNli9wsRM0RUWnQNXaVyx6Ig8BnkHgDWtXEywNdSK53WshyPNp', 'Student', 'CPM2023-011', 2, 'Software Engineering', 2.59, 'Cloud and DevOps',     N'Cloud and DevOps track; hands-on coursework with Java, Docker, SQL and REST API Design.', 'https://portfolio.cpim-university.example/lara.sezgin'),
    (112, N'Mert Akın',      'mert.akin@std.cpim-university.example',      '$2b$12$c2owxERQufrRXI9i3z7.SBClbAx3jtHu0HONMwE5R9AjI6pVd8lSl', 'Student', 'CPM2023-012', 2, 'Computer Engineering', 3.48, 'Embedded Systems',     N'Embedded Systems track; hands-on coursework with Embedded C, Python, MQTT and JavaScript.', NULL),
    (113, N'Naz Çelebi',     'naz.celebi@std.cpim-university.example',     '$2b$12$4qypth5MaE6qRS5ilEcfxbl41s54qE4Q9VXXxNjI/QZWKhmmO8WZE', 'Student', 'CPM2023-013', 2, 'Software Engineering', 3.46, 'Embedded Systems',     N'Embedded Systems track; hands-on coursework with Embedded C, Python and MQTT.', 'https://portfolio.cpim-university.example/naz.celebi'),
    (114, N'Onur Tekeli',    'onur.tekeli@std.cpim-university.example',    '$2b$12$ciITcjIZ0BfoaaP/E8BZYdZz4skyLLg5J7jRlqUfewaT1fm55hY9f', 'Student', 'CPM2023-014', 2, 'Software Engineering', 3.60, 'Web Technologies',     N'Web Technologies track; hands-on coursework with JavaScript, React, SQL and REST API Design.', 'https://portfolio.cpim-university.example/onur.tekeli'),
    (115, N'Pınar Duman',    'pinar.duman@std.cpim-university.example',    '$2b$12$rfKP7NBA8uWu1TNp8q2H4jRnl../tq69jF9PCWxqeyPBkh5B0.jy4', 'Student', 'CPM2023-015', 2, 'Computer Engineering', 3.73, 'Data Science',         N'Data Science track; hands-on coursework with Python, SQL, Machine Learning and Data Visualization.', 'https://portfolio.cpim-university.example/pinar.duman'),
    (116, N'Rüzgar Işık',    'ruzgar.isik@std.cpim-university.example',    '$2b$12$cfCSdkSJ6UTrMAYai7EPhdU4dnJHshuzCuEyE/K31q9iq8castFd6', 'Student', 'CPM2023-016', 2, 'Software Engineering', 3.41, 'Information Security', N'Information Security track; hands-on coursework with Python, Cybersecurity and SQL.', NULL),
    (117, N'Sude Karahan',   'sude.karahan@std.cpim-university.example',   '$2b$12$J5JBxB4lgTIKG83l5Elw1QdAboGe1vCepdKaGAiFosLPvoHecspp3', 'Student', 'CPM2023-017', 2, 'Computer Engineering', 3.66, 'Mobile Development',   N'Mobile Development track; hands-on coursework with Flutter, Java, UI/UX Design and Docker.', 'https://portfolio.cpim-university.example/sude.karahan'),
    (118, N'Tarık Ünver',    'tarik.unver@std.cpim-university.example',    '$2b$12$BK75y8Iu//KhTJ1nCYYNuIM/8rSL6S93kd6cOP94BBV0QmUTTj/E/', 'Student', 'CPM2023-018', 2, 'Software Engineering', 2.32, 'Cloud and DevOps',     N'Cloud and DevOps track; hands-on coursework with Java, Docker, SQL and REST API Design.', 'https://portfolio.cpim-university.example/tarik.unver'),
    (119, N'Umut Gedik',     'umut.gedik@std.cpim-university.example',     '$2b$12$oxBj33/swapvg4nsvsF1xsaE33X.tZxP0y2CkYfAA5uWA/HfvWrIt', 'Student', 'CPM2023-019', 2, 'Software Engineering', 2.80, 'Cloud and DevOps',     N'Cloud and DevOps track; hands-on coursework with Java, Docker, SQL, REST API Design and Natural Language Processing.', 'https://portfolio.cpim-university.example/umut.gedik'),
    (120, N'Vildan Acar',    'vildan.acar@std.cpim-university.example',    '$2b$12$BdrGD9wMHYr3ud97miSEi4K.so20jv501MxLUM9vHAJWn.1P8Jpb.', 'Student', 'CPM2023-020', 2, 'Computer Engineering', 2.66, 'Embedded Systems',     N'Embedded Systems track; hands-on coursework with Embedded C, Python and MQTT.', NULL),
    (121, N'Yiğit Bayram',   'yigit.bayram@std.cpim-university.example',   '$2b$12$WdL/16/FL9Tfp.EfkRxuQ4b2rw8owZD98EdIdTEXxUVtWpUa5vDpW', 'Student', 'CPM2023-021', 2, 'Software Engineering', 2.65, 'Web Technologies',     N'Web Technologies track; hands-on coursework with JavaScript, React, SQL and REST API Design.', 'https://portfolio.cpim-university.example/yigit.bayram'),
    (122, N'Zeynep Korkut',  'zeynep.korkut@std.cpim-university.example',  '$2b$12$XUhojZtB0YFBjuy0A1V4LRlbsWqGDpqPZV2JMnv7xIAMmW914/iI8', 'Student', 'CPM2023-022', 2, 'Computer Engineering', 2.90, 'Data Science',         N'Data Science track; hands-on coursework with Python, SQL, Machine Learning, Data Visualization and C#.', 'https://portfolio.cpim-university.example/zeynep.korkut'),
    (123, N'Alp Erkan',      'alp.erkan@std.cpim-university.example',      '$2b$12$2fMjIdTqEl1WphYfaMMNKMS5PlN41zR4FJ9APNJga60JFRViGPyk6', 'Student', 'CPM2023-023', 2, 'Software Engineering', 3.08, 'Information Security', N'Information Security track; hands-on coursework with Python, Cybersecurity and SQL.', 'https://portfolio.cpim-university.example/alp.erkan'),
    (124, N'Buse Taner',     'buse.taner@std.cpim-university.example',     '$2b$12$bCeBg4ee76MMst295AwzWuSiuAtacRitcp1Z3w0yQTDLN4T7BiDa7', 'Student', 'CPM2023-024', 2, 'Software Engineering', 3.62, 'Mobile Development',   N'Mobile Development track; hands-on coursework with Flutter, Java and UI/UX Design.', NULL),
    (125, N'Çağan Polat',    'cagan.polat@std.cpim-university.example',    '$2b$12$GIhykw4bwt7vG1zeQICaiLq.4EVQu9fRY8UwXUx/7rlKLtS58rVbX', 'Student', 'CPM2023-025', 2, 'Computer Engineering', 2.77, 'Mobile Development',   N'Mobile Development track; hands-on coursework with Flutter, Java and UI/UX Design.', 'https://portfolio.cpim-university.example/cagan.polat'),
    (126, N'Damla Ekinci',   'damla.ekinci@std.cpim-university.example',   '$2b$12$/G8w8Y6USvMWEmf9T7WXVPndcMxGkpsRvFzNZAoLAPxX2H1mJkC1C', 'Student', 'CPM2023-026', 2, 'Software Engineering', 2.83, 'Cloud and DevOps',     N'Cloud and DevOps track; hands-on coursework with Java, Docker, SQL and REST API Design.', 'https://portfolio.cpim-university.example/damla.ekinci'),
    (127, N'Eren Yücel',     'eren.yucel@std.cpim-university.example',     '$2b$12$3CtBBtGhAD0V202H0aKEUPsLrUywxCQTz8jXjK9bSw6VCoqE7OBu2', 'Student', 'CPM2023-027', 2, 'Computer Engineering', 3.69, 'Embedded Systems',     N'Embedded Systems track; hands-on coursework with Embedded C, Python and MQTT.', 'https://portfolio.cpim-university.example/eren.yucel'),
    (128, N'Feyza Baran',    'feyza.baran@std.cpim-university.example',    '$2b$12$98.amP7BnI5MN1bg5e8uH2LbxZgpzXBxqtUQpQFdlq1hY7w7ha3Tc', 'Student', 'CPM2023-028', 2, 'Software Engineering', 2.32, 'Web Technologies',     N'Web Technologies track; hands-on coursework with JavaScript, React, SQL and REST API Design.', NULL),
    (129, N'Gökçe Aydemir',  'gokce.aydemir@std.cpim-university.example',  '$2b$12$7M1zttStjNhTleTCNJjZ1s04P53KhVTYyXpQqAUBlPL99NwaKC2SM', 'Student', 'CPM2023-029', 2, 'Software Engineering', 2.28, 'Data Science',         N'Data Science track; hands-on coursework with Python, SQL, Machine Learning and Data Visualization.', 'https://portfolio.cpim-university.example/gokce.aydemir'),
    (130, N'Halil Sönmez',   'halil.sonmez@std.cpim-university.example',   '$2b$12$Cqcb3bsCiJI89Egj2tN6gPHFWACcNPMLXe92f7Cg0GsdAN2qD2FJc', 'Student', 'CPM2023-030', 2, 'Computer Engineering', 2.30, 'Information Security', N'Information Security track; hands-on coursework with Python, Cybersecurity, SQL and C#.', 'https://portfolio.cpim-university.example/halil.sonmez'),
    (131, N'İpek Vural',     'ipek.vural@std.cpim-university.example',     '$2b$12$DbxSaLTiBPc8/jgmDA1yq8nM/SXoQSIlryrFmnlqRQ0P9TX8nuOcx', 'Student', 'CPM2023-031', 2, 'Software Engineering', 3.53, 'Information Security', N'Information Security track; hands-on coursework with Python, Cybersecurity and SQL.', 'https://portfolio.cpim-university.example/ipek.vural'),
    (132, N'Koray Dinçer',   'koray.dincer@std.cpim-university.example',   '$2b$12$rtCMqd/MHd7M9qRyVujFNn0oSG7ehQQzb57U9ernLfOl2H5k9eNg6', 'Student', 'CPM2023-032', 2, 'Computer Engineering', 3.49, 'Mobile Development',   N'Mobile Development track; hands-on coursework with Flutter, Java and UI/UX Design.', NULL),
    (133, N'Leyla Özkan',    'leyla.ozkan@std.cpim-university.example',    '$2b$12$O3tjUw2FxL9j8lIIhoRYxooqd200sFcpihNMB3KZ7DjZ0feDoI1OD', 'Student', 'CPM2023-033', 2, 'Software Engineering', 3.22, 'Cloud and DevOps',     N'Cloud and DevOps track; hands-on coursework with Java, Docker, SQL and REST API Design.', 'https://portfolio.cpim-university.example/leyla.ozkan'),
    (134, N'Metehan Kurt',   'metehan.kurt@std.cpim-university.example',   '$2b$12$C/3AHAZBAJi0NCqphcVE.XVx9wn.mWueNhd2YjA2sASkqu1pY1/O4', 'Student', 'CPM2023-034', 3, 'Software Engineering', 2.60, 'Embedded Systems',     N'Embedded Systems track; hands-on coursework with Embedded C, Python, MQTT and Docker.', 'https://portfolio.cpim-university.example/metehan.kurt'),
    (135, N'Nehir Sayın',    'nehir.sayin@std.cpim-university.example',    '$2b$12$tOBOFQVRPREQZPQO8fWumHgpSSPFy//IY87f3V64ckfy6suK/c2Cx', 'Student', 'CPM2023-035', 3, 'Computer Engineering', 3.45, 'Web Technologies',     N'Web Technologies track; hands-on coursework with JavaScript, React, SQL and REST API Design.', 'https://portfolio.cpim-university.example/nehir.sayin'),
    (136, N'Ozan Güler',     'ozan.guler@std.cpim-university.example',     '$2b$12$o3eLPKP9B0nh6QTSnPJGfG5PIZlAypU17RK04MYMwjThsx7yUskhZ', 'Student', 'CPM2023-036', 3, 'Software Engineering', 2.48, 'Data Science',         N'Data Science track; hands-on coursework with Python, SQL, Machine Learning, Data Visualization and Natural Language Processing.', NULL),
    (137, N'Petek Yaman',    'petek.yaman@std.cpim-university.example',    '$2b$12$kTXISxAt..nl4rXG0LZuxwmg.mWVmstPES05YQu4lj7wUH9tSWifi', 'Student', 'CPM2023-037', 3, 'Computer Engineering', 3.54, 'Data Science',         N'Data Science track; hands-on coursework with Python, SQL, Machine Learning and Data Visualization.', 'https://portfolio.cpim-university.example/petek.yaman'),
    (138, N'Rana Türkmen',   'rana.turkmen@std.cpim-university.example',   '$2b$12$2gdRsYauA0WkiDoSjHDKXEThu1KDqiGbNO8WxOU4bmweW/uzwHqGC', 'Student', 'CPM2023-038', 3, 'Software Engineering', 3.88, 'Information Security', N'Information Security track; hands-on coursework with Python, Cybersecurity and SQL.', 'https://portfolio.cpim-university.example/rana.turkmen'),
    (139, N'Sarp Kıraç',     'sarp.kirac@std.cpim-university.example',     '$2b$12$fLMspnEC/MOE6NrPjmdw.KyagbdL7a23vElMrWRHlTKX3A0C6Sjlf', 'Student', 'CPM2023-039', 3, 'Software Engineering', 3.55, 'Mobile Development',   N'Mobile Development track; hands-on coursework with Flutter, Java, UI/UX Design and C#.', 'https://portfolio.cpim-university.example/sarp.kirac'),
    (140, N'Tuana Bilge',    'tuana.bilge@std.cpim-university.example',    '$2b$12$0diozCQZavtEnS7MjwAsbaxt03sCExApFYCh49lMCrBQAiFrF9K1W', 'Student', 'CPM2023-040', 3, 'Computer Engineering', 2.50, 'Cloud and DevOps',     N'Cloud and DevOps track; hands-on coursework with Java, Docker, SQL and REST API Design.', NULL),
    (141, N'Uras Demirel',   'uras.demirel@std.cpim-university.example',   '$2b$12$KqdYS0QSGkFT.yZrhuq/duM50FJmtcINgul5pIRHx5UyKFFEMHXf2', 'Student', 'CPM2023-041', 3, 'Software Engineering', 2.72, 'Embedded Systems',     N'Embedded Systems track; hands-on coursework with Embedded C, Python and MQTT.', 'https://portfolio.cpim-university.example/uras.demirel'),
    (142, N'Yaren Coşkun',   'yaren.coskun@std.cpim-university.example',   '$2b$12$pibhYyqUUPUvLEDcKMizKKcmF34Uyme5HxNsDWI37xdyn5.mPEq0Y', 'Student', 'CPM2023-042', 3, 'Computer Engineering', 2.72, 'Web Technologies',     N'Web Technologies track; hands-on coursework with JavaScript, React, SQL and REST API Design.', 'https://portfolio.cpim-university.example/yaren.coskun'),
    (143, N'Bora Taşkın',    'bora.taskin@std.cpim-university.example',    '$2b$12$Wxf4FP9jeaVn3By8UreUl8BoagBCViIBFPWIXV9VWsbmQAgWXxtx7', 'Student', 'CPM2023-043', 2, 'Software Engineering', 3.74, 'Web Technologies',     N'Web Technologies track; hands-on coursework with JavaScript, React, SQL and REST API Design.', 'https://portfolio.cpim-university.example/bora.taskin');
SET IDENTITY_INSERT dbo.[User] OFF;

/* -------------------------------------------------------------------------------------
   5. SKILL VOCABULARY AND STUDENT SKILLS
   Designed gaps for Query 7: FPGA Programming is demanded but nobody has it, Natural Language
   Processing is only required by an internal (non-industry) project, Apache Spark only by an
   outdated proposal version, and Blockchain only by a rejected proposal.
   ---------------------------------------------------------------------------------- */
SET IDENTITY_INSERT dbo.Skill ON;
INSERT INTO dbo.Skill
    (skill_id, skill_name, skill_category)
VALUES
    (1,  'Python',                      'Programming'),
    (2,  'Java',                        'Programming'),
    (3,  'C#',                          'Programming'),
    (4,  'JavaScript',                  'Programming'),
    (5,  'React',                       'Web'),
    (6,  'REST API Design',             'Web'),
    (7,  'SQL',                         'Data'),
    (8,  'Machine Learning',            'Data'),
    (9,  'Data Visualization',          'Data'),
    (10, 'Apache Spark',                'Data'),
    (11, 'Docker',                      'DevOps'),
    (12, 'Kubernetes',                  'DevOps'),
    (13, 'Embedded C',                  'Embedded'),
    (14, 'MQTT',                        'Embedded'),
    (15, 'FPGA Programming',            'Embedded'),
    (16, 'Flutter',                     'Mobile'),
    (17, 'UI/UX Design',                'Design'),
    (18, 'Cybersecurity',               'Security'),
    (19, 'Natural Language Processing', 'Data'),
    (20, 'Blockchain',                  'Security');
SET IDENTITY_INSERT dbo.Skill OFF;

INSERT INTO dbo.Student_Skill
    (student_id, skill_id, proficiency_level)
VALUES
    (101, 1,  'Advanced'),
    (101, 7,  'Intermediate'),
    (101, 8,  'Intermediate'),
    (101, 9,  'Beginner'),
    (101, 10, 'Beginner'),
    (102, 1,  'Advanced'),
    (102, 18, 'Intermediate'),
    (102, 7,  'Intermediate'),
    (103, 16, 'Advanced'),
    (103, 2,  'Intermediate'),
    (103, 17, 'Intermediate'),
    (104, 2,  'Advanced'),
    (104, 11, 'Intermediate'),
    (104, 7,  'Intermediate'),
    (104, 6,  'Beginner'),
    (105, 13, 'Advanced'),
    (105, 1,  'Intermediate'),
    (105, 14, 'Intermediate'),
    (106, 4,  'Advanced'),
    (106, 5,  'Intermediate'),
    (106, 7,  'Intermediate'),
    (106, 6,  'Beginner'),
    (107, 4,  'Advanced'),
    (107, 5,  'Intermediate'),
    (107, 7,  'Intermediate'),
    (107, 6,  'Beginner'),
    (108, 1,  'Advanced'),
    (108, 7,  'Intermediate'),
    (108, 8,  'Intermediate'),
    (108, 9,  'Beginner'),
    (108, 2,  'Beginner'),
    (109, 1,  'Advanced'),
    (109, 18, 'Intermediate'),
    (109, 7,  'Intermediate'),
    (110, 16, 'Advanced'),
    (110, 2,  'Intermediate'),
    (110, 17, 'Intermediate'),
    (110, 12, 'Beginner'),
    (111, 2,  'Advanced'),
    (111, 11, 'Intermediate'),
    (111, 7,  'Intermediate'),
    (111, 6,  'Beginner'),
    (112, 13, 'Advanced'),
    (112, 1,  'Intermediate'),
    (112, 14, 'Intermediate'),
    (112, 4,  'Beginner'),
    (113, 13, 'Advanced'),
    (113, 1,  'Intermediate'),
    (113, 14, 'Intermediate'),
    (114, 4,  'Advanced'),
    (114, 5,  'Intermediate'),
    (114, 7,  'Intermediate'),
    (114, 6,  'Beginner'),
    (115, 1,  'Advanced'),
    (115, 7,  'Intermediate'),
    (115, 8,  'Intermediate'),
    (115, 9,  'Beginner'),
    (116, 1,  'Advanced'),
    (116, 18, 'Intermediate'),
    (116, 7,  'Intermediate'),
    (117, 16, 'Advanced'),
    (117, 2,  'Intermediate'),
    (117, 17, 'Intermediate'),
    (117, 11, 'Beginner'),
    (118, 2,  'Advanced'),
    (118, 11, 'Intermediate'),
    (118, 7,  'Intermediate'),
    (118, 6,  'Beginner'),
    (119, 2,  'Advanced'),
    (119, 11, 'Intermediate'),
    (119, 7,  'Intermediate'),
    (119, 6,  'Beginner'),
    (119, 19, 'Beginner'),
    (120, 13, 'Advanced'),
    (120, 1,  'Intermediate'),
    (120, 14, 'Intermediate'),
    (121, 4,  'Advanced'),
    (121, 5,  'Intermediate'),
    (121, 7,  'Intermediate'),
    (121, 6,  'Beginner'),
    (122, 1,  'Advanced'),
    (122, 7,  'Intermediate'),
    (122, 8,  'Intermediate'),
    (122, 9,  'Beginner'),
    (122, 3,  'Beginner'),
    (123, 1,  'Advanced'),
    (123, 18, 'Intermediate'),
    (123, 7,  'Intermediate'),
    (124, 16, 'Advanced'),
    (124, 2,  'Intermediate'),
    (124, 17, 'Intermediate'),
    (125, 16, 'Advanced'),
    (125, 2,  'Intermediate'),
    (125, 17, 'Intermediate'),
    (126, 2,  'Advanced'),
    (126, 11, 'Intermediate'),
    (126, 7,  'Intermediate'),
    (126, 6,  'Beginner'),
    (127, 13, 'Advanced'),
    (127, 1,  'Intermediate'),
    (127, 14, 'Intermediate'),
    (128, 4,  'Advanced'),
    (128, 5,  'Intermediate'),
    (128, 7,  'Intermediate'),
    (128, 6,  'Beginner'),
    (129, 1,  'Advanced'),
    (129, 7,  'Intermediate'),
    (129, 8,  'Intermediate'),
    (129, 9,  'Beginner'),
    (130, 1,  'Advanced'),
    (130, 18, 'Intermediate'),
    (130, 7,  'Intermediate'),
    (130, 3,  'Beginner'),
    (131, 1,  'Advanced'),
    (131, 18, 'Intermediate'),
    (131, 7,  'Intermediate'),
    (132, 16, 'Advanced'),
    (132, 2,  'Intermediate'),
    (132, 17, 'Intermediate'),
    (133, 2,  'Advanced'),
    (133, 11, 'Intermediate'),
    (133, 7,  'Intermediate'),
    (133, 6,  'Beginner'),
    (134, 13, 'Advanced'),
    (134, 1,  'Intermediate'),
    (134, 14, 'Intermediate'),
    (134, 11, 'Beginner'),
    (135, 4,  'Advanced'),
    (135, 5,  'Intermediate'),
    (135, 7,  'Intermediate'),
    (135, 6,  'Beginner'),
    (136, 1,  'Advanced'),
    (136, 7,  'Intermediate'),
    (136, 8,  'Intermediate'),
    (136, 9,  'Beginner'),
    (136, 19, 'Beginner'),
    (137, 1,  'Advanced'),
    (137, 7,  'Intermediate'),
    (137, 8,  'Intermediate'),
    (137, 9,  'Beginner'),
    (138, 1,  'Advanced'),
    (138, 18, 'Intermediate'),
    (138, 7,  'Intermediate'),
    (139, 16, 'Advanced'),
    (139, 2,  'Intermediate'),
    (139, 17, 'Intermediate'),
    (139, 3,  'Beginner'),
    (140, 2,  'Advanced'),
    (140, 11, 'Intermediate'),
    (140, 7,  'Intermediate'),
    (140, 6,  'Beginner'),
    (141, 13, 'Advanced'),
    (141, 1,  'Intermediate'),
    (141, 14, 'Intermediate'),
    (142, 4,  'Advanced'),
    (142, 5,  'Intermediate'),
    (142, 7,  'Intermediate'),
    (142, 6,  'Beginner'),
    (143, 4,  'Advanced'),
    (143, 5,  'Intermediate'),
    (143, 7,  'Intermediate'),
    (143, 6,  'Beginner');

/* -------------------------------------------------------------------------------------
   6. PROPOSALS WITH VERSIONS AND SKILLS (20 proposals)
   Inserted in their initial state; sections 7 and 10 move them through the workflow.
   Final states: 2 Completed, 7 Active, 7 Approved, 1 Rejected, 1 Revisions_Requested, 2 Pending_Review.
   ---------------------------------------------------------------------------------- */
SET IDENTITY_INSERT dbo.Project_Proposal ON;
INSERT INTO dbo.Project_Proposal
    (proposal_id, term_id, submitted_by_user_id, company_id, status)
VALUES
    (1,  1, 31, 1,    'Pending_Review'),
    (2,  1, 36, 4,    'Pending_Review'),
    (3,  1, 40, 7,    'Pending_Review'),
    (4,  2, 31, 1,    'Pending_Review'),
    (5,  2, 33, 2,    'Pending_Review'),
    (6,  2, 35, 3,    'Pending_Review'),
    (7,  2, 37, 4,    'Pending_Review'),
    (8,  2, 38, 5,    'Pending_Review'),
    (9,  2, 39, 6,    'Pending_Review'),
    (10, 2, 36, 4,    'Pending_Review'),
    (11, 2, 40, 7,    'Pending_Review'),
    (12, 2, 17, NULL, 'Pending_Review'),
    (13, 2, 35, 3,    'Pending_Review'),
    (14, 3, 31, 1,    'Pending_Review'),
    (15, 3, 35, 3,    'Pending_Review'),
    (16, 3, 38, 5,    'Pending_Review'),
    (17, 3, 39, 6,    'Pending_Review'),
    (18, 3, 34, 2,    'Pending_Review'),
    (19, 3, 40, 7,    'Pending_Review'),
    (20, 3, 32, 1,    'Pending_Review');
SET IDENTITY_INSERT dbo.Project_Proposal OFF;

-- Proposals 6 and 10 were revised after reviewer feedback, so they have two versions.
INSERT INTO dbo.Proposal_Revision
    (proposal_id, version_no, title, executive_abstract, technical_problem, expected_deliverables, target_budget, legal_constraints, provided_resources, created_at)
VALUES
    (1,
     1,
     'Smart Meter Consumption Dashboard',
     'A web dashboard that shows hourly energy use of 200 base stations.',
     'Consumption data sits in separate files, so abnormal usage is noticed weeks later.',
     'Dashboard, REST API, deployment guide',
     25000.00,
     'NDA required',
     'Anonymised meter data, cloud credits',
     '2025-08-18 10:20:00'),
    (2,
     1,
     'Warehouse Slot Optimisation Tool',
     'A tool that recommends shelf positions from picking history.',
     'Fast-moving items are stored far from the packing area, which lengthens picking routes.',
     'Optimisation service, web interface, test report',
     18000.00,
     'IP shared with the university',
     'Twelve months of picking records',
     '2025-08-21 14:05:00'),
    (3,
     1,
     'Digital Literacy Course Portal',
     'A free course portal for adult learners with low digital skills.',
     'Existing course sites assume experienced users and fail basic accessibility checks.',
     'Responsive portal, accessibility audit',
     NULL,
     'Open source (MIT)',
     'Course texts and volunteer testers',
     '2025-08-25 09:45:00'),
    (4,
     1,
     '5G Cell Outage Prediction Dashboard',
     'Predicts cell outages one hour ahead and shows them on a live map.',
     'Outages are handled after customers complain, because alarm data is not analysed in real time.',
     'Prediction model, web dashboard, operations manual',
     40000.00,
     'NDA required',
     'Six months of alarm logs, GPU server access',
     '2026-07-14 11:00:00'),
    (5,
     1,
     'Secure Drone Telemetry Gateway',
     'An encrypted gateway between small drones and a ground station.',
     'Telemetry of training drones is sent in clear text and can be altered on the way.',
     'Gateway firmware, monitoring screen, security test report',
     60000.00,
     'NDA and export control rules',
     'Two development boards, lab access',
     '2026-07-20 09:30:00'),
    (6,
     1,
     'Card Fraud Detection Platform',
     'A platform that scores card payments for fraud.',
     'The rule engine creates too many false alarms.',
     'Scoring platform',
     45000.00,
     'NDA required',
     'Synthetic payment data',
     '2026-07-22 13:15:00'),
    (6,
     2,
     'Real-Time Card Fraud Detection Service',
     'A service that scores each card payment in under 200 ms and explains the result.',
     'The rule engine creates 30 false alarms per real fraud case and gives analysts no explanation.',
     'Scoring API, analyst screen, model card, load test report',
     45000.00,
     'NDA required',
     'Two million synthetic payments, test environment',
     '2026-08-12 10:40:00'),
    (7,
     1,
     'Last-Mile Route Optimisation API',
     'An API that plans delivery routes with time windows and vehicle limits.',
     'Dispatchers plan 60 routes by hand every morning, and one in five deliveries is late.',
     'Optimisation API, simulation report, integration guide',
     30000.00,
     'IP owned by the sponsor',
     'Historic delivery data, map service licence',
     '2026-07-28 15:20:00'),
    (8,
     1,
     'Tele-Rehabilitation Exercise Tracker',
     'A mobile application that guides patients through home exercises.',
     'Physiotherapists cannot see whether patients complete their exercises between visits.',
     'Mobile application, therapist panel, usability report',
     12000.00,
     'NDA and personal data protection rules',
     'Exercise library, two clinic partners',
     '2026-08-03 12:10:00'),
    (9,
     1,
     'Smart Irrigation Decision Support',
     'Combines soil sensors and weather forecasts to recommend irrigation times.',
     'Farmers irrigate on fixed schedules and use far more water than the crop needs.',
     'Sensor integration, recommendation engine, farmer web panel',
     15000.00,
     'Open source (Apache 2.0)',
     'Ten soil sensors, pilot field in Konya',
     '2026-08-06 16:00:00'),
    (10,
     1,
     'Fleet Maintenance Records',
     'Digital maintenance records for trucks.',
     'Records are on paper.',
     'Web application',
     8000.00,
     NULL,
     NULL,
     '2026-08-10 10:00:00'),
    (10,
     2,
     'Fleet Maintenance Record Digitisation',
     'Replaces paper service books of 140 trucks with a searchable web application.',
     'Service history is lost when trucks change depots, so inspections are missed or repeated.',
     'Web application, data migration script, user guide',
     10000.00,
     'IP shared with the university',
     'Scanned service books, test server',
     '2026-08-24 09:10:00'),
    (11,
     1,
     'Accessible Municipality Forms Library',
     'An open library of web form components that work with screen readers.',
     'Many municipal forms cannot be completed by blind citizens without help.',
     'Component library, WCAG 2.2 audit, documentation site',
     NULL,
     'Open source (MIT)',
     'Five screen reader testers',
     '2026-08-27 11:35:00'),
    (12,
     1,
     'Automated Programming Feedback Assistant',
     'Internal research on written feedback for first-year programming homework.',
     'Teaching assistants need two weeks to comment on 300 submissions.',
     'Research prototype, evaluation study',
     5000.00,
     'Research ethics approval required',
     'Anonymised homework archive',
     '2026-08-19 14:50:00'),
    (13,
     1,
     'Crypto Price Tipping Bot',
     'A chat bot that sends buy and sell tips for crypto assets.',
     'Users want faster trading tips.',
     'Chat bot',
     7000.00,
     NULL,
     NULL,
     '2026-08-30 17:25:00'),
    (14,
     1,
     'Customer Churn Early Warning Platform',
     'Predicts which subscribers are likely to leave in the next 30 days.',
     'Retention offers are sent after the cancellation request, when it is usually too late.',
     'Prediction service, campaign dashboard, monitoring plan',
     35000.00,
     'NDA required',
     'Anonymised subscriber data, cloud credits',
     '2026-11-16 10:30:00'),
    (15,
     1,
     'Invoice Reading and Reconciliation Service',
     'Reads supplier invoices and matches them with payment records.',
     'Accountants compare 4,000 invoices per month by hand.',
     'Document reading service, matching rules, review screen',
     28000.00,
     'NDA required',
     'Sample invoices with labels',
     '2026-11-19 13:45:00'),
    (16,
     1,
     'Clinic Appointment No-Show Predictor',
     'Estimates the probability that a patient misses an appointment.',
     'One in six appointments is missed, while other patients wait three weeks.',
     'Prediction model, reminder workflow, evaluation report',
     9000.00,
     'Personal data protection rules',
     'Anonymised appointment history',
     '2026-11-24 09:20:00'),
    (17,
     1,
     'Cold Chain Sensor Monitoring',
     'Monitors the temperature of refrigerated trucks and warns the driver.',
     'Spoiled loads are discovered only at delivery.',
     'Sensor node firmware, alert service, live map',
     14000.00,
     'IP shared with the university',
     'Eight sensor nodes, one refrigerated truck',
     '2026-11-26 15:05:00'),
    (18,
     1,
     'Radar Signal Annotation Tool',
     'A desktop tool for labelling recorded radar signals.',
     'Engineers label signals in spreadsheets, which is slow and inconsistent.',
     'Annotation tool',
     20000.00,
     'NDA and export control rules',
     'Sample recordings',
     '2026-12-01 11:10:00'),
    (19,
     1,
     'Volunteer Matching Mobile Application',
     'Matches volunteers with nearby social projects by skill and free time.',
     'Coordinators match 900 volunteers by e-mail.',
     'Mobile application, admin panel',
     NULL,
     'Open source (MIT)',
     'Volunteer focus group',
     '2026-12-08 10:15:00'),
    (20,
     1,
     'Call Centre Speech Analytics',
     'Turns recorded calls into searchable topics and mood trends.',
     'Only two percent of calls are checked by hand.',
     'Speech pipeline, supervisor dashboard',
     32000.00,
     'NDA required',
     'One hundred hours of consented recordings',
     '2026-12-10 16:40:00');

INSERT INTO dbo.Proposal_Skill
    (proposal_id, version_no, skill_id, requirement_level)
VALUES
    (1,  1, 5,  'Required'),
    (1,  1, 7,  'Required'),
    (1,  1, 6,  'Required'),
    (1,  1, 11, 'Preferred'),
    (2,  1, 1,  'Required'),
    (2,  1, 7,  'Required'),
    (2,  1, 9,  'Preferred'),
    (3,  1, 4,  'Required'),
    (3,  1, 17, 'Required'),
    (3,  1, 5,  'Preferred'),
    (4,  1, 1,  'Required'),
    (4,  1, 8,  'Required'),
    (4,  1, 5,  'Required'),
    (4,  1, 7,  'Required'),
    (4,  1, 11, 'Preferred'),
    (4,  1, 12, 'Preferred'),
    (5,  1, 13, 'Required'),
    (5,  1, 14, 'Required'),
    (5,  1, 18, 'Required'),
    (5,  1, 15, 'Required'),
    (5,  1, 1,  'Preferred'),
    (6,  1, 1,  'Required'),
    (6,  1, 8,  'Required'),
    (6,  1, 10, 'Required'),
    (6,  1, 12, 'Required'),
    (6,  1, 7,  'Preferred'),
    (6,  2, 1,  'Required'),
    (6,  2, 8,  'Required'),
    (6,  2, 7,  'Required'),
    (6,  2, 6,  'Required'),
    (6,  2, 11, 'Preferred'),
    (7,  1, 2,  'Required'),
    (7,  1, 7,  'Required'),
    (7,  1, 6,  'Required'),
    (7,  1, 11, 'Required'),
    (7,  1, 1,  'Preferred'),
    (8,  1, 16, 'Required'),
    (8,  1, 17, 'Required'),
    (8,  1, 6,  'Required'),
    (8,  1, 8,  'Preferred'),
    (9,  1, 1,  'Required'),
    (9,  1, 14, 'Required'),
    (9,  1, 7,  'Required'),
    (9,  1, 9,  'Preferred'),
    (10, 1, 3,  'Required'),
    (10, 2, 3,  'Required'),
    (10, 2, 7,  'Required'),
    (10, 2, 4,  'Required'),
    (10, 2, 17, 'Preferred'),
    (11, 1, 4,  'Required'),
    (11, 1, 17, 'Required'),
    (11, 1, 5,  'Preferred'),
    (12, 1, 1,  'Required'),
    (12, 1, 19, 'Required'),
    (12, 1, 11, 'Preferred'),
    (13, 1, 20, 'Required'),
    (13, 1, 4,  'Required'),
    (14, 1, 1,  'Required'),
    (14, 1, 8,  'Required'),
    (14, 1, 7,  'Required'),
    (14, 1, 12, 'Required'),
    (14, 1, 9,  'Preferred'),
    (15, 1, 2,  'Required'),
    (15, 1, 6,  'Required'),
    (15, 1, 7,  'Required'),
    (15, 1, 8,  'Preferred'),
    (16, 1, 1,  'Required'),
    (16, 1, 8,  'Required'),
    (16, 1, 9,  'Required'),
    (16, 1, 16, 'Preferred'),
    (17, 1, 13, 'Required'),
    (17, 1, 14, 'Required'),
    (17, 1, 11, 'Required'),
    (17, 1, 15, 'Required'),
    (17, 1, 5,  'Preferred'),
    (18, 1, 3,  'Required'),
    (18, 1, 15, 'Required'),
    (18, 1, 8,  'Preferred'),
    (19, 1, 16, 'Required'),
    (19, 1, 17, 'Required'),
    (19, 1, 7,  'Preferred'),
    (20, 1, 1,  'Required'),
    (20, 1, 19, 'Required'),
    (20, 1, 12, 'Preferred');

-- Liaisons per project; is_primary_evaluator = 1 marks the primary liaison. Proposal 12 is internal research and has none.
INSERT INTO dbo.Project_Liaison
    (proposal_id, liaison_user_id, liaison_role, is_primary_evaluator)
VALUES
    (1,  31, 'Contract Signatory', 0),
    (1,  32, 'Technical Mentor',   1),
    (2,  36, 'Product Owner',      1),
    (3,  40, 'Product Owner',      1),
    (4,  31, 'Contract Signatory', 0),
    (4,  32, 'Technical Mentor',   1),
    (5,  33, 'Contract Signatory', 0),
    (5,  34, 'Technical Mentor',   1),
    (6,  35, 'Technical Mentor',   1),
    (7,  36, 'Product Owner',      0),
    (7,  37, 'Technical Mentor',   1),
    (8,  38, 'Technical Mentor',   1),
    (9,  39, 'Technical Mentor',   1),
    (10, 36, 'Product Owner',      1),
    (11, 40, 'Product Owner',      1),
    (13, 35, 'Technical Mentor',   1),
    (14, 31, 'Contract Signatory', 0),
    (14, 32, 'Technical Mentor',   1),
    (15, 35, 'Technical Mentor',   1),
    (16, 38, 'Technical Mentor',   1),
    (17, 39, 'Technical Mentor',   1),
    (18, 34, 'Technical Mentor',   1),
    (19, 40, 'Product Owner',      1),
    (20, 32, 'Technical Mentor',   1);

/* -------------------------------------------------------------------------------------
   7. FACULTY REVIEWS AND VETTING DECISIONS
   Every approved proposal has at least two reviews of its latest version (trg_Proposal_Rules).
   ---------------------------------------------------------------------------------- */
SET IDENTITY_INSERT dbo.Proposal_Review ON;
INSERT INTO dbo.Proposal_Review
    (review_id, proposal_id, version_no, reviewer_user_id, technical_depth_score, feasibility_score, educational_value_score, recommendation, written_feedback, reviewed_at)
VALUES
    (1,  1,  1, 12, 8.50, 8.00, 8.00, 'Approve',           'Clear scope and usable data.', '2025-09-08 09:00:00'),
    (2,  1,  1, 19, 8.00, 7.50, 8.50, 'Approve',           'Good balance of front-end and data work.', '2025-09-09 10:07:00'),
    (3,  2,  1, 13, 7.50, 8.00, 7.50, 'Approve',           'Well-defined optimisation problem.', '2025-09-08 11:14:00'),
    (4,  2,  1, 18, 8.00, 7.00, 8.00, 'Approve',           'Feasible if the first version uses heuristics.', '2025-09-10 12:21:00'),
    (5,  3,  1, 15, 6.50, 9.00, 8.00, 'Approve',           'Modest technical depth but high social value.', '2025-09-09 13:28:00'),
    (6,  3,  1, 17, 7.00, 8.50, 8.00, 'Approve',           'Suitable for a team interested in accessibility.', '2025-09-11 14:35:00'),
    (7,  4,  1, 12, 9.00, 7.50, 9.00, 'Approve',           'Strong data science content and clear success criteria.', '2026-08-10 15:42:00'),
    (8,  4,  1, 17, 8.50, 8.00, 9.00, 'Approve',           'The live map requirement is realistic.', '2026-08-12 16:49:00'),
    (9,  5,  1, 13, 9.50, 6.50, 9.00, 'Approve',           'Demanding, but the hardware support reduces the risk.', '2026-08-11 09:56:00'),
    (10, 5,  1, 20, 9.00, 7.00, 8.50, 'Approve',           'FPGA part must stay small.', '2026-08-13 10:03:00'),
    (11, 6,  1, 12, 7.50, 4.00, 7.00, 'Request_Revisions', 'Spark and Kubernetes are not realistic in eight months.', '2026-08-04 11:10:00'),
    (12, 6,  1, 16, 7.00, 5.00, 7.50, 'Request_Revisions', 'Response time target and explanation of results are missing.', '2026-08-05 12:17:00'),
    (13, 6,  2, 12, 9.00, 8.00, 9.00, 'Approve',           'All comments on version 1 were addressed.', '2026-08-20 13:24:00'),
    (14, 6,  2, 16, 8.50, 8.00, 9.00, 'Approve',           'Scope is now measurable.', '2026-08-21 14:31:00'),
    (15, 7,  1, 14, 8.50, 8.00, 8.00, 'Approve',           'Good algorithmic content.', '2026-08-14 15:38:00'),
    (16, 7,  1, 17, 8.00, 8.50, 8.50, 'Approve',           'Integration guide is a useful deliverable.', '2026-08-17 16:45:00'),
    (17, 8,  1, 15, 7.00, 7.50, 8.50, 'Approve',           'Clinic partners make testing possible.', '2026-08-18 09:52:00'),
    (18, 8,  1, 18, 7.50, 7.00, 8.00, 'Approve',           'Personal data rules must be planned early.', '2026-08-19 10:59:00'),
    (19, 9,  1, 14, 8.00, 8.00, 8.50, 'Approve',           'Pilot field gives real feedback.', '2026-08-20 11:06:00'),
    (20, 9,  1, 20, 8.50, 7.50, 8.50, 'Approve',           'Sensor count is manageable.', '2026-08-21 12:13:00'),
    (21, 10, 1, 13, 4.50, 8.00, 5.00, 'Request_Revisions', 'Too little detail about data migration and users.', '2026-08-17 13:20:00'),
    (22, 10, 1, 18, 5.00, 7.50, 5.50, 'Request_Revisions', 'Expected deliverables must be specified.', '2026-08-18 14:27:00'),
    (23, 10, 2, 13, 6.50, 8.50, 7.00, 'Approve',           'Migration script adds sufficient depth.', '2026-09-07 15:34:00'),
    (24, 10, 2, 18, 6.50, 8.00, 7.50, 'Approve',           'Clear and feasible.', '2026-09-08 16:41:00'),
    (25, 11, 1, 15, 6.50, 8.50, 8.50, 'Approve',           'Good fit for web-oriented teams.', '2026-09-07 09:48:00'),
    (26, 11, 1, 17, 7.00, 8.00, 9.00, 'Approve',           'High educational value in accessibility.', '2026-09-09 10:55:00'),
    (27, 12, 1, 13, 8.50, 7.50, 8.50, 'Approve',           'Interesting research question.', '2026-09-08 11:02:00'),
    (28, 12, 1, 16, 8.00, 7.00, 8.00, 'Approve',           'Ethics approval must be ready before data access.', '2026-09-10 12:09:00'),
    (29, 13, 1, 14, 3.00, 6.00, 2.00, 'Reject',            'No engineering problem, and financial advice raises legal issues.', '2026-09-09 13:16:00'),
    (30, 13, 1, 16, 2.50, 5.50, 2.00, 'Reject',            'Not suitable as a capstone project.', '2026-09-10 14:23:00'),
    (31, 14, 1, 12, 8.50, 7.50, 8.50, 'Approve',           'Realistic data and clear business target.', '2026-12-02 15:30:00'),
    (32, 14, 1, 19, 8.50, 8.00, 8.50, 'Approve',           'Monitoring plan is a strong point.', '2026-12-03 16:37:00'),
    (33, 15, 1, 13, 8.00, 8.00, 8.00, 'Approve',           'Matching rules give enough depth.', '2026-12-04 09:44:00'),
    (34, 15, 1, 18, 7.50, 8.00, 8.00, 'Approve',           'Well-prepared proposal.', '2026-12-07 10:51:00'),
    (35, 16, 1, 15, 7.50, 8.50, 8.00, 'Approve',           'Suitable size for a team of three.', '2026-12-08 11:58:00'),
    (36, 16, 1, 17, 7.50, 8.00, 8.50, 'Approve',           'Fairness of the model should be checked.', '2026-12-09 12:05:00'),
    (37, 17, 1, 14, 8.50, 7.00, 8.50, 'Approve',           'Firmware and cloud parts are balanced.', '2026-12-10 13:12:00'),
    (38, 17, 1, 20, 9.00, 7.00, 8.50, 'Approve',           'Good use of the sensor nodes.', '2026-12-11 14:19:00'),
    (39, 18, 1, 16, 7.00, 5.00, 6.50, 'Request_Revisions', 'File formats and labelling workflow are not described.', '2026-12-14 15:26:00'),
    (40, 18, 1, 20, 7.50, 5.50, 7.00, 'Request_Revisions', 'Explain which part needs the FPGA.', '2026-12-15 16:33:00'),
    (41, 19, 1, 15, 6.50, 8.00, 8.00, 'Approve',           'First review; the panel is not complete yet.', '2026-12-18 09:40:00');
SET IDENTITY_INSERT dbo.Proposal_Review OFF;

-- Coordinator decisions. Proposals 19 (one review so far) and 20 (no review yet) stay Pending_Review.
UPDATE dbo.Project_Proposal SET status = 'Approved', approved_by_user_id = 11 WHERE proposal_id IN (1, 2, 3, 4, 5, 6, 7, 8, 9, 10);
UPDATE dbo.Project_Proposal SET status = 'Approved', approved_by_user_id = 16 WHERE proposal_id IN (11, 12, 14, 15, 16, 17);
UPDATE dbo.Project_Proposal SET status = 'Rejected'            WHERE proposal_id = 13;
UPDATE dbo.Project_Proposal SET status = 'Revisions_Requested' WHERE proposal_id = 18;

/* -------------------------------------------------------------------------------------
   8. TEAMS AND MEMBERSHIPS (11 teams of 3 to 5 accepted members)
   ---------------------------------------------------------------------------------- */
SET IDENTITY_INSERT dbo.Team ON;
INSERT INTO dbo.Team
    (team_id, team_name, term_id, lead_student_id, created_at)
VALUES
    (1,  N'Vertex',     1, 101, '2025-09-17 10:05:00'),
    (2,  N'BitForge',   1, 105, '2025-09-18 10:10:00'),
    (3,  N'Signal',     2, 108, '2026-09-15 10:15:00'),
    (4,  N'Skyline',    2, 112, '2026-09-16 10:20:00'),
    (5,  N'Quantix',    2, 115, '2026-09-17 10:25:00'),
    (6,  N'RouteX',     2, 120, '2026-09-15 10:30:00'),
    (7,  N'Pulse',      2, 124, '2026-09-16 10:35:00'),
    (8,  N'GreenByte',  2, 127, '2026-09-17 10:40:00'),
    (9,  N'Orbit',      2, 131, '2026-09-15 10:45:00'),
    (10, N'Nova',       3, 134, '2026-12-15 10:50:00'),
    (11, N'CodeHarbor', 3, 138, '2026-12-16 10:55:00');
SET IDENTITY_INSERT dbo.Team OFF;

-- Seat numbers 1-5 are used by accepted members only. Team 5 (Quantix) is full.
INSERT INTO dbo.Team_Membership
    (team_id, student_id, invitation_status, seat_no, team_role, invited_at, responded_at)
VALUES
    (1,  101, 'Accepted', 1,    'Project Manager',    '2025-09-17 10:05:00', '2025-09-17 10:05:00'),
    (1,  102, 'Accepted', 2,    'Software Architect', '2025-09-17 10:15:00', '2025-09-17 19:09:00'),
    (1,  103, 'Accepted', 3,    'QA Lead',            '2025-09-17 10:15:00', '2025-09-17 23:16:00'),
    (1,  104, 'Accepted', 4,    'DevOps Engineer',    '2025-09-17 10:15:00', '2025-09-18 04:23:00'),
    (2,  105, 'Accepted', 1,    'Project Manager',    '2025-09-18 10:10:00', '2025-09-18 10:10:00'),
    (2,  106, 'Accepted', 2,    'Software Architect', '2025-09-18 10:20:00', '2025-09-18 18:42:00'),
    (2,  107, 'Accepted', 3,    'QA Lead',            '2025-09-18 10:20:00', '2025-09-18 23:49:00'),
    (3,  108, 'Accepted', 1,    'Project Manager',    '2026-09-15 10:15:00', '2026-09-15 10:15:00'),
    (3,  109, 'Accepted', 2,    'Software Architect', '2026-09-15 10:25:00', '2026-09-15 19:08:00'),
    (3,  110, 'Accepted', 3,    'QA Lead',            '2026-09-15 10:25:00', '2026-09-16 00:15:00'),
    (3,  111, 'Accepted', 4,    'DevOps Engineer',    '2026-09-15 10:25:00', '2026-09-16 05:22:00'),
    (4,  112, 'Accepted', 1,    'Project Manager',    '2026-09-16 10:20:00', '2026-09-16 10:20:00'),
    (4,  113, 'Accepted', 2,    'Software Architect', '2026-09-16 10:30:00', '2026-09-16 18:41:00'),
    (4,  114, 'Accepted', 3,    'QA Lead',            '2026-09-16 10:30:00', '2026-09-16 23:48:00'),
    (4,  143, 'Declined', NULL, NULL,                 '2026-09-16 11:20:00', '2026-09-17 16:20:00'),
    (5,  115, 'Accepted', 1,    'Project Manager',    '2026-09-17 10:25:00', '2026-09-17 10:25:00'),
    (5,  116, 'Accepted', 2,    'Software Architect', '2026-09-17 10:35:00', '2026-09-17 19:07:00'),
    (5,  117, 'Accepted', 3,    'QA Lead',            '2026-09-17 10:35:00', '2026-09-18 00:14:00'),
    (5,  118, 'Accepted', 4,    'DevOps Engineer',    '2026-09-17 10:35:00', '2026-09-18 05:21:00'),
    (5,  119, 'Accepted', 5,    'UI/UX Developer',    '2026-09-17 10:35:00', '2026-09-18 10:28:00'),
    (6,  120, 'Accepted', 1,    'Project Manager',    '2026-09-15 10:30:00', '2026-09-15 10:30:00'),
    (6,  121, 'Accepted', 2,    'Software Architect', '2026-09-15 10:40:00', '2026-09-15 18:47:00'),
    (6,  122, 'Accepted', 3,    'QA Lead',            '2026-09-15 10:40:00', '2026-09-15 23:54:00'),
    (6,  123, 'Accepted', 4,    'DevOps Engineer',    '2026-09-15 10:40:00', '2026-09-16 05:01:00'),
    (7,  124, 'Accepted', 1,    'Project Manager',    '2026-09-16 10:35:00', '2026-09-16 10:35:00'),
    (7,  125, 'Accepted', 2,    'Software Architect', '2026-09-16 10:45:00', '2026-09-16 19:20:00'),
    (7,  126, 'Accepted', 3,    'QA Lead',            '2026-09-16 10:45:00', '2026-09-17 00:27:00'),
    (8,  127, 'Accepted', 1,    'Project Manager',    '2026-09-17 10:40:00', '2026-09-17 10:40:00'),
    (8,  128, 'Accepted', 2,    'Software Architect', '2026-09-17 10:50:00', '2026-09-17 19:46:00'),
    (8,  129, 'Accepted', 3,    'QA Lead',            '2026-09-17 10:50:00', '2026-09-17 23:53:00'),
    (8,  130, 'Accepted', 4,    'DevOps Engineer',    '2026-09-17 10:50:00', '2026-09-18 05:00:00'),
    (9,  131, 'Accepted', 1,    'Project Manager',    '2026-09-15 10:45:00', '2026-09-15 10:45:00'),
    (9,  132, 'Accepted', 2,    'Software Architect', '2026-09-15 10:55:00', '2026-09-15 19:19:00'),
    (9,  133, 'Accepted', 3,    'QA Lead',            '2026-09-15 10:55:00', '2026-09-16 00:26:00'),
    (10, 134, 'Accepted', 1,    'Project Manager',    '2026-12-15 10:50:00', '2026-12-15 10:50:00'),
    (10, 135, 'Accepted', 2,    'Software Architect', '2026-12-15 11:00:00', '2026-12-15 19:45:00'),
    (10, 136, 'Accepted', 3,    'QA Lead',            '2026-12-15 11:00:00', '2026-12-16 00:52:00'),
    (10, 137, 'Accepted', 4,    'DevOps Engineer',    '2026-12-15 11:00:00', '2026-12-16 05:59:00'),
    (10, 141, 'Pending',  NULL, NULL,                 '2026-12-18 09:00:00', NULL),
    (11, 138, 'Accepted', 1,    'Project Manager',    '2026-12-16 10:55:00', '2026-12-16 10:55:00'),
    (11, 139, 'Accepted', 2,    'Software Architect', '2026-12-16 11:05:00', '2026-12-16 19:18:00'),
    (11, 140, 'Accepted', 3,    'QA Lead',            '2026-12-16 11:05:00', '2026-12-17 00:25:00'),
    (11, 142, 'Pending',  NULL, NULL,                 '2026-12-19 12:30:00', NULL);

/* -------------------------------------------------------------------------------------
   9. PROJECT BIDS (3 to 5 ranked bids per team)
   EDGE CASE 1: no team ranks proposal 11 (Accessible Municipality Forms Library).
   ---------------------------------------------------------------------------------- */
INSERT INTO dbo.Project_Bid
    (team_id, proposal_id, priority_rank, pitch_statement, nda_ip_agreed, updated_at)
VALUES
    (1,  1,  1, 'Two members built dashboards in earlier courses. This is our first choice.', 1, '2025-09-30 09:03:00'),
    (1,  2,  2, 'We solved a similar packing problem in the algorithms course. It is close to our main interest.', 1, '2025-09-30 10:03:00'),
    (1,  3,  3, 'Accessibility is the graduation topic of our designer. It fits the skills of our team.', 1, '2025-09-30 11:03:00'),
    (2,  2,  1, 'We solved a similar packing problem in the algorithms course. This is our first choice.', 1, '2025-10-01 05:06:00'),
    (2,  3,  2, 'Accessibility is the graduation topic of our designer. It is close to our main interest.', 1, '2025-10-01 06:06:00'),
    (2,  1,  3, 'Two members built dashboards in earlier courses. It fits the skills of our team.', 1, '2025-10-01 07:06:00'),
    (3,  4,  1, 'Our data science members already trained time-series models. This is our first choice.', 1, '2026-10-01 01:09:00'),
    (3,  6,  2, 'Fraud detection matches our machine learning background. It is close to our main interest.', 1, '2026-10-01 02:09:00'),
    (3,  7,  3, 'We enjoy optimisation problems and know the REST stack well. It fits the skills of our team.', 1, '2026-10-01 03:09:00'),
    (4,  5,  1, 'We have hands-on experience with development boards and secure protocols. This is our first choice.', 1, '2026-09-28 13:12:00'),
    (4,  4,  2, 'Our data science members already trained time-series models. It is close to our main interest.', 1, '2026-09-28 14:12:00'),
    (4,  8,  3, 'We have a mobile developer and a designer in the team. It fits the skills of our team.', 1, '2026-09-28 15:12:00'),
    (4,  6,  4, 'Fraud detection matches our machine learning background. We would also be happy with this project.', 1, '2026-09-28 16:12:00'),
    (5,  6,  1, 'Fraud detection matches our machine learning background. This is our first choice.', 1, '2026-09-29 09:15:00'),
    (5,  4,  2, 'Our data science members already trained time-series models. It is close to our main interest.', 1, '2026-09-29 10:15:00'),
    (5,  5,  3, 'We have hands-on experience with development boards and secure protocols. It fits the skills of our team.', 1, '2026-09-29 11:15:00'),
    (6,  6,  1, 'Fraud detection matches our machine learning background. This is our first choice.', 1, '2026-09-30 05:18:00'),
    (6,  7,  2, 'We enjoy optimisation problems and know the REST stack well. It is close to our main interest.', 1, '2026-09-30 06:18:00'),
    (6,  4,  3, 'Our data science members already trained time-series models. It fits the skills of our team.', 1, '2026-09-30 07:18:00'),
    (6,  9,  4, 'One member grew up on a farm and knows the pilot region. We would also be happy with this project.', 1, '2026-09-30 08:18:00'),
    (7,  8,  1, 'We have a mobile developer and a designer in the team. This is our first choice.', 1, '2026-10-01 01:21:00'),
    (7,  6,  2, 'Fraud detection matches our machine learning background. It is close to our main interest.', 1, '2026-10-01 02:21:00'),
    (7,  12, 3, 'We want to contribute to research on programming education. It fits the skills of our team.', 1, '2026-10-01 03:21:00'),
    (8,  6,  1, 'Fraud detection matches our machine learning background. This is our first choice.', 1, '2026-09-28 13:24:00'),
    (8,  9,  2, 'One member grew up on a farm and knows the pilot region. It is close to our main interest.', 1, '2026-09-28 14:24:00'),
    (8,  7,  3, 'We enjoy optimisation problems and know the REST stack well. It fits the skills of our team.', 1, '2026-09-28 15:24:00'),
    (8,  5,  4, 'We have hands-on experience with development boards and secure protocols. We would also be happy with this project.', 1, '2026-09-28 16:24:00'),
    (8,  4,  5, 'Our data science members already trained time-series models. It is our reserve option.', 1, '2026-09-28 17:24:00'),
    (9,  6,  1, 'Fraud detection matches our machine learning background. This is our first choice.', 1, '2026-09-29 09:27:00'),
    (9,  4,  2, 'Our data science members already trained time-series models. It is close to our main interest.', 0, '2026-09-29 10:27:00'),
    (9,  7,  3, 'We enjoy optimisation problems and know the REST stack well. It fits the skills of our team.', 1, '2026-09-29 11:27:00'),
    (9,  10, 4, 'We can deliver a solid web application and a clean data migration. We would also be happy with this project.', 1, '2026-09-29 12:27:00'),
    (10, 14, 1, 'Our team has completed two prediction projects. This is our first choice.', 1, '2026-12-20 06:30:00'),
    (10, 16, 2, 'The project fits our interest in health data. It is close to our main interest.', 1, '2026-12-20 07:30:00'),
    (10, 15, 3, 'We are strong in Java back-end development. It fits the skills of our team.', 1, '2026-12-20 08:30:00'),
    (11, 14, 1, 'Our team has completed two prediction projects. This is our first choice.', 1, '2026-12-21 02:33:00'),
    (11, 15, 2, 'We are strong in Java back-end development. It is close to our main interest.', 1, '2026-12-21 03:33:00'),
    (11, 17, 3, 'We want to combine firmware and cloud work. It fits the skills of our team.', 1, '2026-12-21 04:33:00'),
    (11, 16, 4, 'The project fits our interest in health data. We would also be happy with this project.', 1, '2026-12-21 05:33:00');

/* -------------------------------------------------------------------------------------
   10. PROJECT ALLOCATION
   Each UPDATE passes trg_Proposal_Rules (team size, number of bids, same term, advising capacity).
   Teams 10 and 11 stay unassigned: bidding for Spring 2026/27 is open until 15 January 2027.
   ---------------------------------------------------------------------------------- */
UPDATE dbo.Project_Proposal
SET    status = 'Active', assigned_team_id = 1, advisor_user_id = 19, is_manual_override = 0,
       workspace_url = 'https://workspace.cpim-university.example/vertex', allocated_at = '2025-10-06 09:00:00'
WHERE  proposal_id = 1;
UPDATE dbo.Project_Proposal
SET    status = 'Active', assigned_team_id = 2, advisor_user_id = 15, is_manual_override = 0,
       workspace_url = 'https://workspace.cpim-university.example/bitforge', allocated_at = '2025-10-06 09:00:00'
WHERE  proposal_id = 2;
UPDATE dbo.Project_Proposal
SET    status = 'Active', assigned_team_id = 3, advisor_user_id = 12, is_manual_override = 0,
       workspace_url = 'https://workspace.cpim-university.example/signal', allocated_at = '2026-10-05 09:00:00'
WHERE  proposal_id = 4;
UPDATE dbo.Project_Proposal
SET    status = 'Active', assigned_team_id = 4, advisor_user_id = 13, is_manual_override = 0,
       workspace_url = 'https://workspace.cpim-university.example/skyline', allocated_at = '2026-10-05 09:00:00'
WHERE  proposal_id = 5;
UPDATE dbo.Project_Proposal
SET    status = 'Active', assigned_team_id = 5, advisor_user_id = 12, is_manual_override = 0,
       workspace_url = 'https://workspace.cpim-university.example/quantix', allocated_at = '2026-10-05 09:00:00'
WHERE  proposal_id = 6;
UPDATE dbo.Project_Proposal
SET    status = 'Active', assigned_team_id = 6, advisor_user_id = 17, is_manual_override = 0,
       workspace_url = 'https://workspace.cpim-university.example/routex', allocated_at = '2026-10-05 09:00:00'
WHERE  proposal_id = 7;
UPDATE dbo.Project_Proposal
SET    status = 'Active', assigned_team_id = 7, advisor_user_id = 18, is_manual_override = 0,
       workspace_url = 'https://workspace.cpim-university.example/pulse', allocated_at = '2026-10-05 09:00:00'
WHERE  proposal_id = 8;
UPDATE dbo.Project_Proposal
SET    status = 'Active', assigned_team_id = 8, advisor_user_id = 14, is_manual_override = 0,
       workspace_url = 'https://workspace.cpim-university.example/greenbyte', allocated_at = '2026-10-05 09:00:00'
WHERE  proposal_id = 9;

-- EDGE CASE 2: Orbit lost its first three choices (proposals 6, 4 and 7) to other teams, so the
-- coordinator assigned its fourth choice manually (is_manual_override = 1).
UPDATE dbo.Project_Proposal
SET    status = 'Active', assigned_team_id = 9, advisor_user_id = 13, is_manual_override = 1,
       workspace_url = 'https://workspace.cpim-university.example/orbit', allocated_at = '2026-10-06 11:30:00'
WHERE  proposal_id = 10;

/* -------------------------------------------------------------------------------------
   11. MILESTONES AND RUBRICS
   3 milestones in 2025/26 and 4 in Fall 2026/27 (Milestone 4 is still open). The prototype
   milestones use a 50/50 track weight, all others 60/40.
   ---------------------------------------------------------------------------------- */
SET IDENTITY_INSERT dbo.Milestone ON;
INSERT INTO dbo.Milestone
    (milestone_id, term_id, name, description, open_date, hard_deadline, late_penalty_pct_per_day, final_grade_weight_pct, faculty_eval_weight_pct, industry_eval_weight_pct, created_by_admin_id)
VALUES
    (1, 1, 'Milestone 1: Software Requirements Specification', 'SRS document with use cases and acceptance criteria.', '2025-10-06 09:00:00', '2025-10-31 23:59:59', 5.00,  20.00, 60.00, 40.00, 1),
    (2, 1, 'Milestone 2: Architecture and Design', 'Architecture document, database design and interface sketches.', '2025-11-01 09:00:00', '2025-11-28 23:59:59', 5.00,  30.00, 60.00, 40.00, 1),
    (3, 1, 'Milestone 3: Working Prototype', 'Running prototype, source code and demonstration video.', '2025-11-29 09:00:00', '2026-01-09 23:59:59', 10.00, 50.00, 50.00, 50.00, 1),
    (4, 2, 'Milestone 1: Software Requirements Specification', 'SRS document with use cases and acceptance criteria.', '2026-10-05 09:00:00', '2026-10-30 23:59:59', 5.00,  20.00, 60.00, 40.00, 1),
    (5, 2, 'Milestone 2: Architecture and Design', 'Architecture document, database design and interface sketches.', '2026-10-31 09:00:00', '2026-11-27 23:59:59', 5.00,  25.00, 60.00, 40.00, 1),
    (6, 2, 'Milestone 3: Working Prototype', 'Running prototype, source code and demonstration video.', '2026-11-28 09:00:00', '2026-12-18 23:59:59', 10.00, 25.00, 50.00, 50.00, 1),
    (7, 2, 'Milestone 4: Final Product and Demo', 'Final product, technical report and live demonstration.', '2026-12-19 09:00:00', '2027-01-15 23:59:59', 10.00, 30.00, 60.00, 40.00, 1);
SET IDENTITY_INSERT dbo.Milestone OFF;

-- The weights of each evaluator track add up to 100 per milestone; max_points differ on purpose,
-- so scores must be normalised before they are weighted (Query 6).
SET IDENTITY_INSERT dbo.Rubric_Criterion ON;
INSERT INTO dbo.Rubric_Criterion
    (criterion_id, milestone_id, criterion_name, max_points, weight_pct, evaluator_track)
VALUES
    (1,  1, 'Requirements completeness',   50.00,  40.00, 'Faculty'),
    (2,  1, 'Use case and model quality',  50.00,  35.00, 'Faculty'),
    (3,  1, 'Document quality',            20.00,  25.00, 'Faculty'),
    (4,  1, 'Business value alignment',    100.00, 60.00, 'Industry'),
    (5,  1, 'Stakeholder communication',   10.00,  40.00, 'Industry'),
    (6,  2, 'Architectural soundness',     100.00, 50.00, 'Faculty'),
    (7,  2, 'Database design',             50.00,  30.00, 'Faculty'),
    (8,  2, 'Justification of trade-offs', 20.00,  20.00, 'Faculty'),
    (9,  2, 'Production feasibility',      100.00, 60.00, 'Industry'),
    (10, 2, 'Security and compliance',     50.00,  40.00, 'Industry'),
    (11, 3, 'Functional completeness',     100.00, 50.00, 'Faculty'),
    (12, 3, 'Code quality',                50.00,  30.00, 'Faculty'),
    (13, 3, 'Test coverage',               20.00,  20.00, 'Faculty'),
    (14, 3, 'Fit to business need',        100.00, 60.00, 'Industry'),
    (15, 3, 'Usability',                   50.00,  40.00, 'Industry'),
    (16, 4, 'Requirements completeness',   50.00,  40.00, 'Faculty'),
    (17, 4, 'Use case and model quality',  50.00,  35.00, 'Faculty'),
    (18, 4, 'Document quality',            20.00,  25.00, 'Faculty'),
    (19, 4, 'Business value alignment',    100.00, 60.00, 'Industry'),
    (20, 4, 'Stakeholder communication',   10.00,  40.00, 'Industry'),
    (21, 5, 'Architectural soundness',     100.00, 50.00, 'Faculty'),
    (22, 5, 'Database design',             50.00,  30.00, 'Faculty'),
    (23, 5, 'Justification of trade-offs', 20.00,  20.00, 'Faculty'),
    (24, 5, 'Production feasibility',      100.00, 60.00, 'Industry'),
    (25, 5, 'Security and compliance',     50.00,  40.00, 'Industry'),
    (26, 6, 'Functional completeness',     100.00, 50.00, 'Faculty'),
    (27, 6, 'Code quality',                50.00,  30.00, 'Faculty'),
    (28, 6, 'Test coverage',               20.00,  20.00, 'Faculty'),
    (29, 6, 'Fit to business need',        100.00, 60.00, 'Industry'),
    (30, 6, 'Usability',                   50.00,  40.00, 'Industry'),
    (31, 7, 'Product quality',             100.00, 60.00, 'Faculty'),
    (32, 7, 'Technical report',            50.00,  40.00, 'Faculty'),
    (33, 7, 'Business impact',             100.00, 70.00, 'Industry'),
    (34, 7, 'Live demonstration',          50.00,  30.00, 'Industry');
SET IDENTITY_INSERT dbo.Rubric_Criterion OFF;

/* -------------------------------------------------------------------------------------
   12. SUBMISSIONS AND FILES
   is_late and days_overdue are not listed: trg_Submission_Rules calculates them.
   EDGE CASE 4: submissions 8 (team 4), 12 (team 7), 28 (team 9) arrive after the deadline.
   ---------------------------------------------------------------------------------- */
SET IDENTITY_INSERT dbo.Submission ON;
INSERT INTO dbo.Submission
    (submission_id, team_id, milestone_id, version_no, uploaded_by_student_id, code_repo_url, demo_video_url, submitted_at)
VALUES
    (1,  1, 1, 1, 103, NULL, NULL, '2025-10-30 22:31:52'),
    (2,  2, 1, 1, 107, 'https://git.cpim-university.example/bitforge/capstone', NULL, '2025-10-30 09:14:45'),
    (3,  1, 2, 1, 104, NULL, NULL, '2025-11-27 15:20:52'),
    (4,  2, 2, 1, 105, 'https://git.cpim-university.example/bitforge/capstone', NULL, '2025-11-27 02:03:45'),
    (5,  1, 3, 1, 101, 'https://git.cpim-university.example/vertex/capstone', 'https://video.cpim-university.example/vertex-m3', '2026-01-08 08:09:52'),
    (6,  2, 3, 1, 106, 'https://git.cpim-university.example/bitforge/capstone', 'https://video.cpim-university.example/bitforge-m3', '2026-01-07 19:52:45'),
    (7,  3, 4, 1, 110, NULL, NULL, '2026-10-28 20:57:38'),
    (8,  4, 4, 1, 114, 'https://git.cpim-university.example/skyline/capstone', NULL, '2026-11-01 13:42:10'),
    (9,  5, 4, 1, 117, NULL, NULL, '2026-10-26 03:23:24'),
    (10, 5, 4, 2, 118, NULL, NULL, '2026-10-30 06:23:24'),
    (11, 6, 4, 1, 122, 'https://git.cpim-university.example/routex/capstone', NULL, '2026-10-29 17:06:17'),
    (12, 7, 4, 1, 126, NULL, NULL, '2026-10-31 00:35:20'),
    (13, 8, 4, 1, 129, 'https://git.cpim-university.example/greenbyte/capstone', NULL, '2026-10-28 15:32:03'),
    (14, 9, 4, 1, 133, NULL, NULL, '2026-10-30 14:15:56'),
    (15, 3, 5, 1, 111, NULL, NULL, '2026-11-25 13:46:38'),
    (16, 4, 5, 1, 112, 'https://git.cpim-university.example/skyline/capstone', NULL, '2026-11-27 12:29:31'),
    (17, 5, 5, 1, 118, NULL, NULL, '2026-11-26 23:12:24'),
    (18, 6, 5, 1, 123, 'https://git.cpim-university.example/routex/capstone', NULL, '2026-11-26 10:55:17'),
    (19, 7, 5, 1, 124, NULL, NULL, '2026-11-25 21:38:10'),
    (20, 8, 5, 1, 130, 'https://git.cpim-university.example/greenbyte/capstone', NULL, '2026-11-25 08:21:03'),
    (21, 9, 5, 1, 131, NULL, NULL, '2026-11-27 07:04:56'),
    (22, 3, 6, 1, 108, 'https://git.cpim-university.example/signal/capstone', 'https://video.cpim-university.example/signal-m3', '2026-12-18 18:35:38'),
    (23, 4, 6, 1, 113, 'https://git.cpim-university.example/skyline/capstone', 'https://video.cpim-university.example/skyline-m3', '2026-12-18 05:18:31'),
    (24, 5, 6, 1, 119, 'https://git.cpim-university.example/quantix/capstone', 'https://video.cpim-university.example/quantix-m3', '2026-12-17 16:01:24'),
    (25, 6, 6, 1, 120, 'https://git.cpim-university.example/routex/capstone', 'https://video.cpim-university.example/routex-m3', '2026-12-17 03:44:17'),
    (26, 7, 6, 1, 125, 'https://git.cpim-university.example/pulse/capstone', 'https://video.cpim-university.example/pulse-m3', '2026-12-16 14:27:10'),
    (27, 8, 6, 1, 127, 'https://git.cpim-university.example/greenbyte/capstone', 'https://video.cpim-university.example/greenbyte-m3', '2026-12-18 13:10:03'),
    (28, 9, 6, 1, 132, 'https://git.cpim-university.example/orbit/capstone', 'https://video.cpim-university.example/orbit-m3', '2026-12-19 03:10:05');
SET IDENTITY_INSERT dbo.Submission OFF;

INSERT INTO dbo.Submission_File
    (submission_id, file_seq, file_name, file_url, file_type)
VALUES
    (1,  1, 'Vertex_SRS_v1.pdf',             'https://files.cpim-university.example/s001/1', 'PDF'),
    (2,  1, 'BitForge_SRS_v1.pdf',           'https://files.cpim-university.example/s002/1', 'PDF'),
    (3,  1, 'Vertex_Architecture_v1.pdf',    'https://files.cpim-university.example/s003/1', 'PDF'),
    (3,  2, 'Vertex_ER_Diagram_v1.png',      'https://files.cpim-university.example/s003/2', 'PNG'),
    (4,  1, 'BitForge_Architecture_v1.pdf',  'https://files.cpim-university.example/s004/1', 'PDF'),
    (4,  2, 'BitForge_ER_Diagram_v1.png',    'https://files.cpim-university.example/s004/2', 'PNG'),
    (5,  1, 'Vertex_Source_v1.zip',          'https://files.cpim-university.example/s005/1', 'ZIP'),
    (5,  2, 'Vertex_Test_Report_v1.pdf',     'https://files.cpim-university.example/s005/2', 'PDF'),
    (6,  1, 'BitForge_Source_v1.zip',        'https://files.cpim-university.example/s006/1', 'ZIP'),
    (6,  2, 'BitForge_Test_Report_v1.pdf',   'https://files.cpim-university.example/s006/2', 'PDF'),
    (7,  1, 'Signal_SRS_v1.pdf',             'https://files.cpim-university.example/s007/1', 'PDF'),
    (8,  1, 'Skyline_SRS_v1.pdf',            'https://files.cpim-university.example/s008/1', 'PDF'),
    (9,  1, 'Quantix_SRS_v1.pdf',            'https://files.cpim-university.example/s009/1', 'PDF'),
    (10, 1, 'Quantix_SRS_v2.pdf',            'https://files.cpim-university.example/s010/1', 'PDF'),
    (11, 1, 'RouteX_SRS_v1.pdf',             'https://files.cpim-university.example/s011/1', 'PDF'),
    (12, 1, 'Pulse_SRS_v1.pdf',              'https://files.cpim-university.example/s012/1', 'PDF'),
    (13, 1, 'GreenByte_SRS_v1.pdf',          'https://files.cpim-university.example/s013/1', 'PDF'),
    (14, 1, 'Orbit_SRS_v1.pdf',              'https://files.cpim-university.example/s014/1', 'PDF'),
    (15, 1, 'Signal_Architecture_v1.pdf',    'https://files.cpim-university.example/s015/1', 'PDF'),
    (15, 2, 'Signal_ER_Diagram_v1.png',      'https://files.cpim-university.example/s015/2', 'PNG'),
    (16, 1, 'Skyline_Architecture_v1.pdf',   'https://files.cpim-university.example/s016/1', 'PDF'),
    (16, 2, 'Skyline_ER_Diagram_v1.png',     'https://files.cpim-university.example/s016/2', 'PNG'),
    (17, 1, 'Quantix_Architecture_v1.pdf',   'https://files.cpim-university.example/s017/1', 'PDF'),
    (17, 2, 'Quantix_ER_Diagram_v1.png',     'https://files.cpim-university.example/s017/2', 'PNG'),
    (18, 1, 'RouteX_Architecture_v1.pdf',    'https://files.cpim-university.example/s018/1', 'PDF'),
    (18, 2, 'RouteX_ER_Diagram_v1.png',      'https://files.cpim-university.example/s018/2', 'PNG'),
    (19, 1, 'Pulse_Architecture_v1.pdf',     'https://files.cpim-university.example/s019/1', 'PDF'),
    (19, 2, 'Pulse_ER_Diagram_v1.png',       'https://files.cpim-university.example/s019/2', 'PNG'),
    (20, 1, 'GreenByte_Architecture_v1.pdf', 'https://files.cpim-university.example/s020/1', 'PDF'),
    (20, 2, 'GreenByte_ER_Diagram_v1.png',   'https://files.cpim-university.example/s020/2', 'PNG'),
    (21, 1, 'Orbit_Architecture_v1.pdf',     'https://files.cpim-university.example/s021/1', 'PDF'),
    (21, 2, 'Orbit_ER_Diagram_v1.png',       'https://files.cpim-university.example/s021/2', 'PNG'),
    (22, 1, 'Signal_Source_v1.zip',          'https://files.cpim-university.example/s022/1', 'ZIP'),
    (22, 2, 'Signal_Test_Report_v1.pdf',     'https://files.cpim-university.example/s022/2', 'PDF'),
    (23, 1, 'Skyline_Source_v1.zip',         'https://files.cpim-university.example/s023/1', 'ZIP'),
    (23, 2, 'Skyline_Test_Report_v1.pdf',    'https://files.cpim-university.example/s023/2', 'PDF'),
    (24, 1, 'Quantix_Source_v1.zip',         'https://files.cpim-university.example/s024/1', 'ZIP'),
    (24, 2, 'Quantix_Test_Report_v1.pdf',    'https://files.cpim-university.example/s024/2', 'PDF'),
    (25, 1, 'RouteX_Source_v1.zip',          'https://files.cpim-university.example/s025/1', 'ZIP'),
    (25, 2, 'RouteX_Test_Report_v1.pdf',     'https://files.cpim-university.example/s025/2', 'PDF'),
    (26, 1, 'Pulse_Source_v1.zip',           'https://files.cpim-university.example/s026/1', 'ZIP'),
    (26, 2, 'Pulse_Test_Report_v1.pdf',      'https://files.cpim-university.example/s026/2', 'PDF'),
    (27, 1, 'GreenByte_Source_v1.zip',       'https://files.cpim-university.example/s027/1', 'ZIP'),
    (27, 2, 'GreenByte_Test_Report_v1.pdf',  'https://files.cpim-university.example/s027/2', 'PDF'),
    (28, 1, 'Orbit_Source_v1.zip',           'https://files.cpim-university.example/s028/1', 'ZIP'),
    (28, 2, 'Orbit_Test_Report_v1.pdf',      'https://files.cpim-university.example/s028/2', 'PDF');

/* -------------------------------------------------------------------------------------
   13. EVALUATIONS (faculty advisor and primary liaison grade the latest version)
   EDGE CASE 5: team 7 (Pulse) receives a Red flag from the sponsor and a Yellow flag from its advisor
   in Milestone 2. The industry evaluation of team 3 for Milestone 3 is still open on purpose.
   ---------------------------------------------------------------------------------- */
SET IDENTITY_INSERT dbo.Evaluation ON;
INSERT INTO dbo.Evaluation
    (evaluation_id, submission_id, evaluator_user_id, overall_comment, risk_flag, risk_notes, evaluated_at)
VALUES
    (1,  1,  19, 'Good work with minor gaps.', 'Green',  NULL, '2025-11-05 11:06:59'),
    (2,  1,  32, 'Good work with minor gaps.', 'Green',  NULL, '2025-11-05 15:13:59'),
    (3,  2,  15, 'Acceptable, but several points need more detail.', 'Green',  NULL, '2025-11-05 12:20:59'),
    (4,  2,  36, 'Acceptable, but several points need more detail.', 'Green',  NULL, '2025-11-05 16:27:59'),
    (5,  3,  19, 'Good work with minor gaps.', 'Green',  NULL, '2025-12-03 11:34:59'),
    (6,  3,  32, 'Excellent work; continue at this pace.', 'Green',  NULL, '2025-12-03 15:41:59'),
    (7,  4,  15, 'Acceptable, but several points need more detail.', 'Yellow', 'Two members carried most of the design work.', '2025-12-03 12:48:59'),
    (8,  4,  36, 'Below expectations; a corrective plan is needed before the next milestone.', NULL,     NULL, '2025-12-03 16:55:59'),
    (9,  5,  19, 'Excellent work; continue at this pace.', 'Green',  NULL, '2026-01-14 11:02:59'),
    (10, 5,  32, 'Excellent work; continue at this pace.', 'Green',  NULL, '2026-01-14 15:09:59'),
    (11, 6,  15, 'Acceptable, but several points need more detail.', 'Green',  NULL, '2026-01-14 12:16:59'),
    (12, 6,  36, 'Good work with minor gaps.', 'Green',  NULL, '2026-01-14 16:23:59'),
    (13, 7,  12, 'Good work with minor gaps.', 'Green',  NULL, '2026-11-04 10:30:59'),
    (14, 7,  32, 'Excellent work; continue at this pace.', 'Green',  NULL, '2026-11-04 14:37:59'),
    (15, 8,  13, 'Good work with minor gaps.', 'Green',  NULL, '2026-11-06 01:27:10'),
    (16, 8,  34, 'Good work with minor gaps.', 'Green',  NULL, '2026-11-06 05:34:10'),
    (17, 10, 12, 'Excellent work; continue at this pace.', 'Green',  NULL, '2026-11-04 12:58:59'),
    (18, 10, 35, 'Excellent work; continue at this pace.', 'Green',  NULL, '2026-11-04 16:05:59'),
    (19, 11, 17, 'Good work with minor gaps.', NULL,     NULL, '2026-11-04 10:12:59'),
    (20, 11, 37, 'Acceptable, but several points need more detail.', NULL,     NULL, '2026-11-04 14:19:59'),
    (21, 12, 18, 'Acceptable, but several points need more detail.', 'Green',  NULL, '2026-11-04 12:02:20'),
    (22, 12, 38, 'Acceptable, but several points need more detail.', 'Green',  NULL, '2026-11-04 16:09:20'),
    (23, 13, 14, 'Excellent work; continue at this pace.', 'Green',  NULL, '2026-11-04 12:40:59'),
    (24, 13, 39, 'Good work with minor gaps.', 'Green',  NULL, '2026-11-04 16:47:59'),
    (25, 14, 13, 'Acceptable, but several points need more detail.', 'Green',  NULL, '2026-11-04 10:54:59'),
    (26, 14, 36, 'Acceptable, but several points need more detail.', 'Green',  NULL, '2026-11-04 14:01:59'),
    (27, 15, 12, 'Excellent work; continue at this pace.', 'Green',  NULL, '2026-12-02 10:08:59'),
    (28, 15, 32, 'Good work with minor gaps.', 'Green',  NULL, '2026-12-02 14:15:59'),
    (29, 16, 13, 'Good work with minor gaps.', 'Green',  NULL, '2026-12-02 11:22:59'),
    (30, 16, 34, 'Acceptable, but several points need more detail.', 'Green',  NULL, '2026-12-02 15:29:59'),
    (31, 17, 12, 'Excellent work; continue at this pace.', 'Green',  NULL, '2026-12-02 12:36:59'),
    (32, 17, 35, 'Excellent work; continue at this pace.', 'Green',  NULL, '2026-12-02 16:43:59'),
    (33, 18, 17, 'Good work with minor gaps.', NULL,     NULL, '2026-12-02 10:50:59'),
    (34, 18, 37, 'Good work with minor gaps.', NULL,     NULL, '2026-12-02 14:57:59'),
    (35, 19, 18, 'Below expectations; a corrective plan is needed before the next milestone.', 'Yellow', 'Database design does not cover the therapist panel; workload is unevenly shared.', '2026-12-02 11:04:59'),
    (36, 19, 38, 'Below expectations; a corrective plan is needed before the next milestone.', 'Red',    'High risk: low scores, unresolved conflict between two members and no answer to our data protection questions.', '2026-12-02 15:11:59'),
    (37, 20, 14, 'Acceptable, but several points need more detail.', 'Green',  NULL, '2026-12-02 12:18:59'),
    (38, 20, 39, 'Below expectations; a corrective plan is needed before the next milestone.', NULL,     NULL, '2026-12-02 16:25:59'),
    (39, 21, 13, 'Acceptable, but several points need more detail.', 'Green',  NULL, '2026-12-02 10:32:59'),
    (40, 21, 36, 'Acceptable, but several points need more detail.', 'Green',  NULL, '2026-12-02 14:39:59'),
    (41, 22, 12, 'Excellent work; continue at this pace.', 'Green',  NULL, '2026-12-21 12:47:00'),
    (42, 23, 13, 'Acceptable, but several points need more detail.', 'Green',  NULL, '2026-12-21 13:54:00'),
    (43, 23, 34, 'Good work with minor gaps.', 'Green',  NULL, '2026-12-21 13:01:00'),
    (44, 24, 12, 'Excellent work; continue at this pace.', 'Green',  NULL, '2026-12-21 14:08:00'),
    (45, 24, 35, 'Excellent work; continue at this pace.', 'Green',  NULL, '2026-12-21 14:15:00'),
    (46, 25, 17, 'Core routing function works only for small inputs; most planned features are missing.', NULL,     NULL, '2026-12-21 15:22:00'),
    (47, 25, 37, 'Core routing function works only for small inputs; most planned features are missing.', NULL,     NULL, '2026-12-21 15:29:00'),
    (48, 26, 18, 'Below expectations; a corrective plan is needed before the next milestone.', NULL,     NULL, '2026-12-21 16:36:00'),
    (49, 26, 38, 'Below expectations; a corrective plan is needed before the next milestone.', NULL,     NULL, '2026-12-21 16:43:00'),
    (50, 27, 14, 'Good work with minor gaps.', 'Green',  NULL, '2026-12-21 09:50:00'),
    (51, 27, 39, 'Good work with minor gaps.', 'Green',  NULL, '2026-12-21 09:57:00'),
    (52, 28, 13, 'Acceptable, but several points need more detail.', 'Yellow', 'Prototype was submitted late and one member missed two advisor meetings.', '2026-12-21 10:04:00'),
    (53, 28, 36, 'Good work with minor gaps.', 'Green',  NULL, '2026-12-21 10:11:00');
SET IDENTITY_INSERT dbo.Evaluation OFF;

INSERT INTO dbo.Evaluation_Score
    (evaluation_id, criterion_id, score, criterion_feedback)
VALUES
    (1,  1,  44.00, NULL),
    (1,  2,  40.50, NULL),
    (1,  3,  16.50, NULL),
    (2,  4,  89.00, NULL),
    (2,  5,  8.50,  NULL),
    (3,  1,  37.50, NULL),
    (3,  2,  35.50, NULL),
    (3,  3,  14.00, NULL),
    (4,  4,  73.00, NULL),
    (4,  5,  6.50,  NULL),
    (5,  6,  91.00, NULL),
    (5,  7,  42.00, NULL),
    (5,  8,  17.00, NULL),
    (6,  9,  91.00, NULL),
    (6,  10, 43.50, NULL),
    (7,  6,  73.00, NULL),
    (7,  7,  34.50, NULL),
    (7,  8,  13.50, NULL),
    (8,  9,  69.00, NULL),
    (8,  10, 31.00, NULL),
    (9,  11, 96.00, NULL),
    (9,  12, 44.50, NULL),
    (9,  13, 18.00, NULL),
    (10, 14, 95.00, NULL),
    (10, 15, 45.50, NULL),
    (11, 11, 82.00, NULL),
    (11, 12, 39.00, NULL),
    (11, 13, 15.50, NULL),
    (12, 14, 85.00, NULL),
    (12, 15, 39.00, NULL),
    (13, 16, 46.00, NULL),
    (13, 17, 42.50, NULL),
    (13, 18, 17.50, NULL),
    (14, 19, 92.00, NULL),
    (14, 20, 9.00,  NULL),
    (15, 16, 42.50, NULL),
    (15, 17, 40.50, NULL),
    (15, 18, 16.00, NULL),
    (16, 19, 83.00, NULL),
    (16, 20, 7.50,  NULL),
    (17, 16, 47.00, NULL),
    (17, 17, 45.00, NULL),
    (17, 18, 18.50, NULL),
    (18, 19, 97.00, NULL),
    (18, 20, 9.50,  NULL),
    (19, 16, 42.00, NULL),
    (19, 17, 38.50, NULL),
    (19, 18, 16.00, NULL),
    (20, 19, 79.00, NULL),
    (20, 20, 7.50,  NULL),
    (21, 16, 40.00, NULL),
    (21, 17, 38.00, NULL),
    (21, 18, 15.00, NULL),
    (22, 19, 77.00, NULL),
    (22, 20, 7.00,  NULL),
    (23, 16, 46.50, NULL),
    (23, 17, 44.50, NULL),
    (23, 18, 18.00, NULL),
    (24, 19, 91.00, NULL),
    (24, 20, 8.50,  NULL),
    (25, 16, 39.50, NULL),
    (25, 17, 36.00, NULL),
    (25, 18, 15.00, NULL),
    (26, 19, 73.00, NULL),
    (26, 20, 7.00,  NULL),
    (27, 21, 92.00, NULL),
    (27, 22, 44.00, NULL),
    (27, 23, 18.00, NULL),
    (28, 24, 89.00, NULL),
    (28, 25, 42.50, NULL),
    (29, 21, 85.00, NULL),
    (29, 22, 39.00, NULL),
    (29, 23, 16.00, NULL),
    (30, 24, 79.00, NULL),
    (30, 25, 37.50, NULL),
    (31, 21, 97.00, NULL),
    (31, 22, 46.50, NULL),
    (31, 23, 18.50, NULL),
    (32, 24, 95.00, NULL),
    (32, 25, 44.00, NULL),
    (33, 21, 86.00, NULL),
    (33, 22, 41.00, NULL),
    (33, 23, 17.00, NULL),
    (34, 24, 84.00, NULL),
    (34, 25, 40.00, NULL),
    (35, 21, 65.00, NULL),
    (35, 22, 29.00, 'Weakest part of this delivery.'),
    (35, 23, 12.00, 'Weakest part of this delivery.'),
    (36, 24, 49.00, 'Weakest part of this delivery.'),
    (36, 25, 22.50, 'Weakest part of this delivery.'),
    (37, 21, 76.00, NULL),
    (37, 22, 36.00, NULL),
    (37, 23, 14.00, NULL),
    (38, 24, 72.00, NULL),
    (38, 25, 32.50, NULL),
    (39, 21, 79.00, NULL),
    (39, 22, 37.50, NULL),
    (39, 23, 15.50, NULL),
    (40, 24, 76.00, NULL),
    (40, 25, 36.00, NULL),
    (41, 26, 94.00, NULL),
    (41, 27, 45.00, NULL),
    (41, 28, 18.00, NULL),
    (42, 26, 83.00, NULL),
    (42, 27, 38.00, NULL),
    (42, 28, 15.50, NULL),
    (43, 29, 83.00, NULL),
    (43, 30, 39.50, NULL),
    (44, 26, 98.00, NULL),
    (44, 27, 47.00, NULL),
    (44, 28, 18.50, NULL),
    (45, 29, 96.00, NULL),
    (45, 30, 44.50, NULL),
    (46, 26, 62.00, NULL),
    (46, 27, 29.00, 'Weakest part of this delivery.'),
    (46, 28, 12.00, 'Weakest part of this delivery.'),
    (47, 29, 66.00, NULL),
    (47, 30, 31.00, NULL),
    (48, 26, 68.00, NULL),
    (48, 27, 30.50, 'Weakest part of this delivery.'),
    (48, 28, 12.50, NULL),
    (49, 29, 61.00, 'Weakest part of this delivery.'),
    (49, 30, 28.50, 'Weakest part of this delivery.'),
    (50, 26, 88.00, NULL),
    (50, 27, 42.00, NULL),
    (50, 28, 16.50, NULL),
    (51, 29, 86.00, NULL),
    (51, 30, 39.50, NULL),
    (52, 26, 80.00, NULL),
    (52, 27, 38.00, NULL),
    (52, 28, 15.50, NULL),
    (53, 29, 84.00, NULL),
    (53, 30, 40.00, NULL);

-- Individual contribution of each team member, given by the faculty advisor.
INSERT INTO dbo.Student_Multiplier
    (evaluation_id, student_id, performance_multiplier)
VALUES
    (1,  101, 1.05),
    (1,  102, 1.00),
    (1,  103, 1.00),
    (1,  104, 1.00),
    (3,  105, 1.00),
    (3,  106, 1.00),
    (3,  107, 1.00),
    (5,  101, 1.05),
    (5,  102, 1.00),
    (5,  103, 1.00),
    (5,  104, 1.00),
    (7,  105, 1.10),
    (7,  106, 1.05),
    (7,  107, 0.85),
    (9,  101, 1.05),
    (9,  102, 1.00),
    (9,  103, 1.00),
    (9,  104, 1.00),
    (11, 105, 1.00),
    (11, 106, 1.00),
    (11, 107, 1.00),
    (13, 108, 1.05),
    (13, 109, 1.00),
    (13, 110, 1.00),
    (13, 111, 1.00),
    (15, 112, 1.00),
    (15, 113, 1.00),
    (15, 114, 1.00),
    (17, 115, 1.05),
    (17, 116, 1.00),
    (17, 117, 1.00),
    (17, 118, 1.00),
    (17, 119, 1.00),
    (19, 120, 1.00),
    (19, 121, 1.00),
    (19, 122, 1.00),
    (19, 123, 1.00),
    (21, 124, 1.05),
    (21, 125, 1.00),
    (21, 126, 1.00),
    (23, 127, 1.00),
    (23, 128, 1.00),
    (23, 129, 1.00),
    (23, 130, 1.00),
    (25, 131, 1.05),
    (25, 132, 1.00),
    (25, 133, 1.00),
    (27, 108, 1.05),
    (27, 109, 1.00),
    (27, 110, 1.00),
    (27, 111, 1.00),
    (29, 112, 1.00),
    (29, 113, 1.00),
    (29, 114, 1.00),
    (31, 115, 1.05),
    (31, 116, 1.00),
    (31, 117, 1.00),
    (31, 118, 1.00),
    (31, 119, 1.00),
    (33, 120, 1.00),
    (33, 121, 1.00),
    (33, 122, 1.00),
    (33, 123, 1.00),
    (35, 124, 1.10),
    (35, 125, 1.05),
    (35, 126, 0.80),
    (37, 127, 1.00),
    (37, 128, 1.00),
    (37, 129, 1.00),
    (37, 130, 1.00),
    (39, 131, 1.05),
    (39, 132, 1.00),
    (39, 133, 1.00),
    (41, 108, 1.05),
    (41, 109, 1.00),
    (41, 110, 1.00),
    (41, 111, 1.00),
    (42, 112, 1.00),
    (42, 113, 1.00),
    (42, 114, 1.00),
    (44, 115, 1.05),
    (44, 116, 1.00),
    (44, 117, 1.00),
    (44, 118, 1.00),
    (44, 119, 1.00),
    (46, 120, 1.00),
    (46, 121, 1.00),
    (46, 122, 1.00),
    (46, 123, 1.00),
    (48, 124, 1.10),
    (48, 125, 1.05),
    (48, 126, 0.80),
    (50, 127, 1.00),
    (50, 128, 1.00),
    (50, 129, 1.00),
    (50, 130, 1.00),
    (52, 131, 1.05),
    (52, 132, 1.05),
    (52, 133, 0.90);

/* -------------------------------------------------------------------------------------
   14. CLOSE THE 2025/26 PROJECTS (they no longer count towards the advising capacity)
   ---------------------------------------------------------------------------------- */
UPDATE dbo.Project_Proposal SET status = 'Completed' WHERE proposal_id IN (1, 2);

COMMIT TRANSACTION;
GO

/* -------------------------------------------------------------------------------------
   15. LOAD CHECK: required volume against loaded volume
   ---------------------------------------------------------------------------------- */
SELECT 'Academic years'                 AS dataset_item, 2 AS required_minimum, COUNT(DISTINCT academic_year) AS loaded FROM dbo.Academic_Term
UNION ALL SELECT 'Students',                    30, COUNT(*) FROM dbo.[User] WHERE user_role = 'Student'
UNION ALL SELECT 'Faculty members',              8, COUNT(*) FROM dbo.[User] WHERE user_role = 'Faculty'
UNION ALL SELECT 'Faculty departments',          2, COUNT(DISTINCT department) FROM dbo.[User] WHERE user_role = 'Faculty'
UNION ALL SELECT 'Companies',                    6, COUNT(*) FROM dbo.Company
UNION ALL SELECT 'Sponsorship tiers',            2, COUNT(DISTINCT sponsorship_tier) FROM dbo.Company
UNION ALL SELECT 'Industry liaisons',            8, COUNT(*) FROM dbo.[User] WHERE user_role = 'Industry_Liaison'
UNION ALL SELECT 'Proposals',                   12, COUNT(*) FROM dbo.Project_Proposal
UNION ALL SELECT 'Proposal states',              4, COUNT(DISTINCT status) FROM dbo.Project_Proposal
UNION ALL SELECT 'Teams',                        8, COUNT(*) FROM dbo.Team
UNION ALL SELECT 'Fewest bids of any team',      3, MIN(b.bid_count) FROM (SELECT COUNT(*) AS bid_count FROM dbo.Project_Bid GROUP BY team_id) AS b
UNION ALL SELECT 'Milestones in Fall 2026/27',   3, COUNT(*) FROM dbo.Milestone WHERE term_id = 2
UNION ALL SELECT 'Graded submissions',           1, COUNT(DISTINCT submission_id) FROM dbo.Evaluation;
GO
