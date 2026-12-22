/* =====================================================================================
   SE 307 Database Management Systems - Term Project Part 2
   File    : 03_queries.sql
   Purpose : The eight business reports of the CPIM system.
   Run     : after 01_schema.ddl and 02_seed_data.sql (SQL Server 2017 or later).

   Every report is ONE self-contained SELECT statement (CTEs are part of the statement).

   Definitions shared by the queries
     * Approved project     : a proposal that has passed the vetting stage. After approval its
                              status is Approved (waiting for a team), Active (allocated) or
                              Completed (closed), so all three states count as approved.
     * Current academic year: the academic year of the latest term that has already started.
                              It is read from Academic_Term and never typed into a query.
     * Latest version       : the highest version_no of a proposal or a submission.
   ===================================================================================== */
USE CPIM;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

/* =====================================================================================
   QUERY 1 - THE PUBLIC PROJECT CATALOGUE
   Report : all approved projects of the current academic year with title, sponsor,
            sponsorship tier, e-mail of the primary liaison and required skills.
   Notes  : - Title and skills come from the latest proposal version.
            - LEFT JOINs keep internal research projects, which have no company or liaison;
              their contact is the faculty member who submitted them.
   ===================================================================================== */
WITH current_year AS
(
    SELECT TOP (1) academic_year
    FROM dbo.Academic_Term
    WHERE start_date <= CAST(GETDATE() AS DATE)
    ORDER BY start_date DESC
),
latest_version AS
(
    SELECT proposal_id, MAX(version_no) AS version_no
    FROM dbo.Proposal_Revision
    GROUP BY proposal_id
),
required_skills AS
(
    SELECT ps.proposal_id,
           STRING_AGG(s.skill_name, ', ') WITHIN GROUP (ORDER BY s.skill_name) AS skill_list
    FROM dbo.Proposal_Skill AS ps
    JOIN latest_version     AS lv ON lv.proposal_id = ps.proposal_id AND lv.version_no = ps.version_no
    JOIN dbo.Skill          AS s  ON s.skill_id = ps.skill_id
    WHERE ps.requirement_level = 'Required'
    GROUP BY ps.proposal_id
)
SELECT r.title                                        AS project_title,
       COALESCE(c.legal_name, N'Internal Research')   AS sponsoring_company,
       COALESCE(c.sponsorship_tier, 'Not applicable') AS sponsorship_tier,
       COALESCE(liaison.email, submitter.email)       AS primary_contact_email,
       COALESCE(rs.skill_list, 'None listed')         AS required_skills,
       t.semester                                     AS semester,
       CASE WHEN p.assigned_team_id IS NULL THEN 'Open' ELSE 'Allocated' END AS availability
FROM dbo.Project_Proposal       AS p
JOIN dbo.Academic_Term          AS t         ON t.term_id = p.term_id
JOIN current_year               AS cy        ON cy.academic_year = t.academic_year
JOIN latest_version             AS lv        ON lv.proposal_id = p.proposal_id
JOIN dbo.Proposal_Revision      AS r         ON r.proposal_id = lv.proposal_id AND r.version_no = lv.version_no
JOIN dbo.[User]                 AS submitter ON submitter.user_id = p.submitted_by_user_id
LEFT JOIN dbo.Company           AS c         ON c.company_id = p.company_id
LEFT JOIN dbo.Project_Liaison   AS pl        ON pl.proposal_id = p.proposal_id AND pl.is_primary_evaluator = 1
LEFT JOIN dbo.[User]            AS liaison   ON liaison.user_id = pl.liaison_user_id
LEFT JOIN required_skills       AS rs        ON rs.proposal_id = p.proposal_id
WHERE p.status IN ('Approved', 'Active', 'Completed')
ORDER BY t.start_date, project_title;
GO

/* =====================================================================================
   QUERY 2 - UNMATCHED PROPOSALS AND "AT-RISK" TEAMS
   Report : (a) approved projects that received no bid from any team and
            (b) active teams that have submitted bids but have no project yet.
   Notes  : - One unified result; issue_type tells the two groups apart.
            - NOT EXISTS is used because it stays correct when a column contains NULL.
            - Active team = a team of the current academic year.
   ===================================================================================== */
WITH current_year AS
(
    SELECT TOP (1) academic_year
    FROM dbo.Academic_Term
    WHERE start_date <= CAST(GETDATE() AS DATE)
    ORDER BY start_date DESC
)
SELECT 'Project without bids'                     AS issue_type,
       p.proposal_id                              AS record_id,
       r.title                                    AS project_or_team_name,
       CONCAT(t.academic_year, ' ', t.semester)   AS term,
       0                                          AS bids_count,
       CONCAT('Sponsor: ', COALESCE(c.legal_name, N'Internal Research')) AS details
FROM dbo.Project_Proposal  AS p
JOIN dbo.Academic_Term     AS t ON t.term_id = p.term_id
JOIN dbo.Proposal_Revision AS r ON r.proposal_id = p.proposal_id
                               AND r.version_no = (SELECT MAX(v.version_no)
                                                   FROM dbo.Proposal_Revision AS v
                                                   WHERE v.proposal_id = p.proposal_id)
LEFT JOIN dbo.Company      AS c ON c.company_id = p.company_id
WHERE p.status IN ('Approved', 'Active', 'Completed')
  AND NOT EXISTS (SELECT 1 FROM dbo.Project_Bid AS b WHERE b.proposal_id = p.proposal_id)

UNION ALL

SELECT 'Team without project',
       tm.team_id,
       tm.team_name,
       CONCAT(t.academic_year, ' ', t.semester),
       COUNT(*),
       CONCAT('Team lead: ', lead_student.email)
FROM dbo.Team          AS tm
JOIN dbo.Academic_Term AS t            ON t.term_id = tm.term_id
JOIN current_year      AS cy           ON cy.academic_year = t.academic_year
JOIN dbo.Project_Bid   AS b            ON b.team_id = tm.team_id          -- inner join: the team has bids
JOIN dbo.[User]        AS lead_student ON lead_student.user_id = tm.lead_student_id
WHERE NOT EXISTS (SELECT 1 FROM dbo.Project_Proposal AS p WHERE p.assigned_team_id = tm.team_id)
GROUP BY tm.team_id, tm.team_name, t.academic_year, t.semester, lead_student.email
ORDER BY issue_type, record_id;
GO

/* =====================================================================================
   QUERY 3 - BIDDING POPULARITY AND COMPETITION INDEX
   Report : for every approved project the number of bidding teams, the number of #1 choices
            and the competition index (bids / project capacity), most competitive first.
   Notes  : - LEFT JOIN + COUNT(b.team_id) gives 0, not 1, for a project without bids.
            - Capacity is 1 for every project, because the schema allocates a project to at
              most one team (UX_Proposal_AssignedTeam). NULLIF still guards the division.
   ===================================================================================== */
WITH bid_counts AS
(
    SELECT p.proposal_id,
           p.term_id,
           1                                                      AS project_capacity,
           COUNT(b.team_id)                                       AS total_bids,
           COUNT(CASE WHEN b.priority_rank = 1 THEN 1 END)        AS first_choice_count
    FROM dbo.Project_Proposal AS p
    LEFT JOIN dbo.Project_Bid AS b ON b.proposal_id = p.proposal_id
    WHERE p.status IN ('Approved', 'Active', 'Completed')
    GROUP BY p.proposal_id, p.term_id
)
SELECT r.title                                   AS project_title,
       CONCAT(t.academic_year, ' ', t.semester)  AS term,
       bc.total_bids                             AS total_bidding_teams,
       bc.first_choice_count                     AS first_choice_count,
       bc.project_capacity                       AS project_capacity,
       CAST(bc.total_bids * 1.0 / NULLIF(bc.project_capacity, 0) AS DECIMAL(6,2)) AS competition_index
FROM bid_counts            AS bc
JOIN dbo.Academic_Term     AS t ON t.term_id = bc.term_id
JOIN dbo.Proposal_Revision AS r ON r.proposal_id = bc.proposal_id
                               AND r.version_no = (SELECT MAX(v.version_no)
                                                   FROM dbo.Proposal_Revision AS v
                                                   WHERE v.proposal_id = bc.proposal_id)
ORDER BY competition_index DESC, first_choice_count DESC, project_title;
GO

/* =====================================================================================
   QUERY 4 - FACULTY ADVISING WORKLOAD AND CAPACITY AUDIT
   Report : every faculty member with department, advising quota, number of teams advised
            now, remaining capacity and workload status.
   Notes  : - The status filter is in the ON clause, not in WHERE; otherwise faculty members
              without a team would disappear from the report.
            - Only Active projects count; completed projects of past years do not.
            - Inactive is tested first, so 0 teams is never reported as Full or Available.
   ===================================================================================== */
WITH workload AS
(
    SELECT f.user_id,
           f.full_name,
           f.department,
           f.advising_capacity,
           COUNT(p.proposal_id) AS current_teams
    FROM dbo.[User] AS f
    LEFT JOIN dbo.Project_Proposal AS p ON p.advisor_user_id = f.user_id
                                       AND p.status = 'Active'
    WHERE f.user_role = 'Faculty'
    GROUP BY f.user_id, f.full_name, f.department, f.advising_capacity
)
SELECT full_name                          AS faculty_member,
       department                         AS department,
       advising_capacity                  AS max_advising_quota,
       current_teams                      AS teams_currently_advised,
       CASE WHEN current_teams >= advising_capacity THEN 0
            ELSE advising_capacity - current_teams
       END                                AS remaining_capacity,
       CASE WHEN current_teams = 0                  THEN 'Inactive'
            WHEN current_teams >= advising_capacity THEN 'Full'
            ELSE 'Available'
       END                                AS [Workload Status]
FROM workload
ORDER BY department, faculty_member;
GO

/* =====================================================================================
   QUERY 5 - MILESTONE SUBMISSION COMPLIANCE AND PENALTY REPORT
   Report : all team submissions for one milestone with due date, submission date, days
            overdue, configured daily penalty and final penalty percentage.
   Notes  : - To report on another milestone, change the pattern in target_milestone.
            - Final penalty = days overdue x daily penalty, limited to 100 percent.
            - Resubmissions are listed too; is_latest_version marks the one that is graded.
   ===================================================================================== */
WITH current_year AS
(
    SELECT TOP (1) academic_year
    FROM dbo.Academic_Term
    WHERE start_date <= CAST(GETDATE() AS DATE)
    ORDER BY start_date DESC
),
target_milestone AS
(
    SELECT m.milestone_id, m.name, m.hard_deadline, m.late_penalty_pct_per_day
    FROM dbo.Milestone     AS m
    JOIN dbo.Academic_Term AS t  ON t.term_id = m.term_id
    JOIN current_year      AS cy ON cy.academic_year = t.academic_year
    WHERE m.name LIKE 'Milestone 1:%'              -- <<< milestone to report on
)
SELECT tm.team_name                    AS team_name,
       r.title                         AS project_title,
       s.version_no                    AS submission_version,
       CASE WHEN s.version_no = MAX(s.version_no) OVER (PARTITION BY s.team_id, s.milestone_id)
            THEN 'Yes' ELSE 'No' END   AS is_latest_version,
       ms.hard_deadline                AS due_date,
       s.submitted_at                  AS actual_submission_date,
       s.days_overdue                  AS days_overdue,
       ms.late_penalty_pct_per_day     AS late_penalty_pct_per_day,
       CAST(CASE WHEN s.days_overdue * ms.late_penalty_pct_per_day > 100 THEN 100
                 ELSE s.days_overdue * ms.late_penalty_pct_per_day
            END AS DECIMAL(5,2))       AS final_penalty_pct
FROM target_milestone       AS ms
JOIN dbo.Submission         AS s  ON s.milestone_id = ms.milestone_id
JOIN dbo.Team               AS tm ON tm.team_id = s.team_id
JOIN dbo.Project_Proposal   AS p  ON p.assigned_team_id = s.team_id
JOIN dbo.Proposal_Revision  AS r  ON r.proposal_id = p.proposal_id
                                 AND r.version_no = (SELECT MAX(v.version_no)
                                                     FROM dbo.Proposal_Revision AS v
                                                     WHERE v.proposal_id = p.proposal_id)
ORDER BY tm.team_name, s.version_no;
GO

/* =====================================================================================
   QUERY 6 - COMPREHENSIVE MILESTONE GRADEBOOK
   Report : master grade sheet of a completed milestone.
   Method : 1. Each criterion score is divided by its max_points, then weighted:
               track score = SUM(score / max_points x weight) / SUM(weight) x 100
            2. weighted score = faculty score x faculty weight + industry score x industry
               weight (weights are read from Milestone, for example 60 / 40)
            3. final grade = weighted score - late penalty (same rule as Query 5), minimum 0
   Notes  : - Only the latest submission version of each team is graded.
            - If one of the two evaluations is missing, the final grade stays NULL and
              grade_status says so, instead of showing a misleading number.
   ===================================================================================== */
WITH current_year AS
(
    SELECT TOP (1) academic_year
    FROM dbo.Academic_Term
    WHERE start_date <= CAST(GETDATE() AS DATE)
    ORDER BY start_date DESC
),
graded_submission AS
(
    SELECT s.submission_id,
           s.team_id,
           m.faculty_eval_weight_pct,
           m.industry_eval_weight_pct,
           CASE WHEN s.days_overdue * m.late_penalty_pct_per_day > 100 THEN 100
                ELSE s.days_overdue * m.late_penalty_pct_per_day
           END AS penalty_pct,
           ROW_NUMBER() OVER (PARTITION BY s.team_id, s.milestone_id ORDER BY s.version_no DESC) AS version_order
    FROM dbo.Submission    AS s
    JOIN dbo.Milestone     AS m  ON m.milestone_id = s.milestone_id
    JOIN dbo.Academic_Term AS t  ON t.term_id = m.term_id
    JOIN current_year      AS cy ON cy.academic_year = t.academic_year
    WHERE m.name LIKE 'Milestone 1:%'              -- <<< milestone to report on
),
track_score AS
(
    SELECT e.submission_id,
           c.evaluator_track,
           SUM(es.score * c.weight_pct / c.max_points) / NULLIF(SUM(c.weight_pct), 0) * 100 AS score_pct
    FROM dbo.Evaluation       AS e
    JOIN dbo.Evaluation_Score AS es ON es.evaluation_id = e.evaluation_id
    JOIN dbo.Rubric_Criterion AS c  ON c.criterion_id = es.criterion_id
    GROUP BY e.submission_id, c.evaluator_track
),
weighted AS
(
    SELECT g.submission_id,
           g.team_id,
           g.faculty_eval_weight_pct,
           g.industry_eval_weight_pct,
           g.penalty_pct,
           f.score_pct AS faculty_score,
           i.score_pct AS industry_score,
           (f.score_pct * g.faculty_eval_weight_pct + i.score_pct * g.industry_eval_weight_pct) / 100 AS weighted_score
    FROM graded_submission AS g
    LEFT JOIN track_score  AS f ON f.submission_id = g.submission_id AND f.evaluator_track = 'Faculty'
    LEFT JOIN track_score  AS i ON i.submission_id = g.submission_id AND i.evaluator_track = 'Industry'
    WHERE g.version_order = 1
)
SELECT tm.team_name                                  AS team_name,
       r.title                                       AS project_title,
       CAST(w.faculty_score  AS DECIMAL(5,2))        AS faculty_score,
       CAST(w.industry_score AS DECIMAL(5,2))        AS industry_score,
       CONCAT(CAST(w.faculty_eval_weight_pct AS INT), ' / ',
              CAST(w.industry_eval_weight_pct AS INT)) AS faculty_industry_weight,
       CAST(w.weighted_score AS DECIMAL(5,2))        AS weighted_score,
       CAST(w.penalty_pct    AS DECIMAL(5,2))        AS late_penalty_pct,
       CAST(CASE WHEN w.weighted_score - w.penalty_pct < 0 THEN 0
                 ELSE w.weighted_score - w.penalty_pct
            END AS DECIMAL(5,2))                     AS final_grade,
       CASE WHEN w.weighted_score IS NOT NULL THEN 'Final'
            ELSE 'Evaluation missing' END            AS grade_status
FROM weighted               AS w
JOIN dbo.Team               AS tm ON tm.team_id = w.team_id
JOIN dbo.Project_Proposal   AS p  ON p.assigned_team_id = w.team_id
JOIN dbo.Proposal_Revision  AS r  ON r.proposal_id = p.proposal_id
                                 AND r.version_no = (SELECT MAX(v.version_no)
                                                     FROM dbo.Proposal_Revision AS v
                                                     WHERE v.proposal_id = p.proposal_id)
ORDER BY final_grade DESC, team_name;
GO

/* =====================================================================================
   QUERY 7 - INDUSTRY DEMAND VS. STUDENT SKILL SUPPLY (GAP ANALYSIS)
   Report : for every skill the number of approved industry projects that require it, the
            number of registered students who have it, and the supply-demand ratio.
   Notes  : - Demand counts only company-sponsored, approved projects, only the latest
              proposal version and only skills marked Required.
            - Demand and supply are aggregated separately before they are joined. Joining
              both detail tables directly would multiply the rows and inflate the counts.
            - Ratio = students / projects. NULLIF returns NULL when there is no demand.
            - Below 3.00 there are fewer skilled students than one minimum-size team (3)
              per project, which is reported as Short supply.
   ===================================================================================== */
WITH demand AS
(
    SELECT ps.skill_id,
           COUNT(DISTINCT ps.proposal_id) AS project_count
    FROM dbo.Proposal_Skill   AS ps
    JOIN dbo.Project_Proposal AS p ON p.proposal_id = ps.proposal_id
    WHERE p.company_id IS NOT NULL
      AND p.status IN ('Approved', 'Active', 'Completed')
      AND ps.requirement_level = 'Required'
      AND ps.version_no = (SELECT MAX(v.version_no)
                           FROM dbo.Proposal_Revision AS v
                           WHERE v.proposal_id = ps.proposal_id)
    GROUP BY ps.skill_id
),
supply AS
(
    SELECT skill_id,
           COUNT(*) AS student_count          -- (student_id, skill_id) is the primary key
    FROM dbo.Student_Skill
    GROUP BY skill_id
),
gap AS
(
    SELECT s.skill_name,
           s.skill_category,
           COALESCE(d.project_count, 0) AS demand_projects,
           COALESCE(u.student_count, 0) AS supply_students
    FROM dbo.Skill   AS s
    LEFT JOIN demand AS d ON d.skill_id = s.skill_id
    LEFT JOIN supply AS u ON u.skill_id = s.skill_id
)
SELECT skill_name,
       skill_category,
       demand_projects,
       supply_students,
       CAST(supply_students * 1.0 / NULLIF(demand_projects, 0) AS DECIMAL(6,2)) AS supply_demand_ratio,
       CASE WHEN demand_projects = 0                   THEN 'No industry demand'
            WHEN supply_students = 0                   THEN 'No supply'
            WHEN supply_students < 3 * demand_projects THEN 'Short supply'
            ELSE 'Sufficient'
       END AS gap_status
FROM gap
ORDER BY CASE WHEN demand_projects = 0 THEN 1 ELSE 0 END,   -- demanded skills first
         supply_demand_ratio,                               -- scarcest first
         demand_projects DESC,
         skill_name;
GO

/* =====================================================================================
   QUERY 8 - HIGH-RISK TEAM EARLY WARNING MONITOR
   Report : active teams with a Yellow or Red flag in any milestone evaluation, OR with a drop
            of more than 15 points between the previous and the most recent graded milestone.
   Notes  : - One row per team and offending milestone.
            - Milestone grades follow exactly the rule of Query 6 (rubric weights, track
              weights, late penalty, latest version). Grades with a missing evaluation are
              left out, because they would look like a drop.
            - Milestones are ordered by deadline, not by name or identifier.
            - Current average grade = mean of the team's final milestone grades so far.
   ===================================================================================== */
WITH active_team AS
(
    SELECT p.assigned_team_id AS team_id, p.advisor_user_id
    FROM dbo.Project_Proposal AS p
    WHERE p.status = 'Active'
),
track_score AS
(
    SELECT e.submission_id,
           c.evaluator_track,
           SUM(es.score * c.weight_pct / c.max_points) / NULLIF(SUM(c.weight_pct), 0) * 100 AS score_pct
    FROM dbo.Evaluation       AS e
    JOIN dbo.Evaluation_Score AS es ON es.evaluation_id = e.evaluation_id
    JOIN dbo.Rubric_Criterion AS c  ON c.criterion_id = es.criterion_id
    GROUP BY e.submission_id, c.evaluator_track
),
milestone_grade AS
(
    SELECT s.team_id,
           s.milestone_id,
           m.hard_deadline,
           (f.score_pct * m.faculty_eval_weight_pct + i.score_pct * m.industry_eval_weight_pct) / 100
             - CASE WHEN s.days_overdue * m.late_penalty_pct_per_day > 100 THEN 100
                    ELSE s.days_overdue * m.late_penalty_pct_per_day END AS net_grade
    FROM active_team    AS a
    JOIN dbo.Submission AS s ON s.team_id = a.team_id
    JOIN dbo.Milestone  AS m ON m.milestone_id = s.milestone_id
    JOIN track_score    AS f ON f.submission_id = s.submission_id AND f.evaluator_track = 'Faculty'
    JOIN track_score    AS i ON i.submission_id = s.submission_id AND i.evaluator_track = 'Industry'
    WHERE s.version_no = (SELECT MAX(x.version_no)
                          FROM dbo.Submission AS x
                          WHERE x.team_id = s.team_id AND x.milestone_id = s.milestone_id)
),
grade_history AS
(
    SELECT team_id,
           milestone_id,
           CASE WHEN net_grade < 0 THEN 0 ELSE net_grade END AS final_grade,
           LAG(CASE WHEN net_grade < 0 THEN 0 ELSE net_grade END)
               OVER (PARTITION BY team_id ORDER BY hard_deadline)               AS previous_grade,
           ROW_NUMBER() OVER (PARTITION BY team_id ORDER BY hard_deadline DESC) AS recency
    FROM milestone_grade
),
average_grade AS
(
    SELECT team_id, AVG(final_grade) AS avg_grade
    FROM grade_history
    GROUP BY team_id
),
warnings AS
(
    -- Rule 1: Yellow or Red flag from any evaluator in any milestone
    SELECT s.team_id,
           s.milestone_id,
           CAST(CONCAT(e.risk_flag, ' flag by ', u.full_name, ': ', e.risk_notes) AS NVARCHAR(MAX)) AS risk_note
    FROM active_team    AS a
    JOIN dbo.Submission AS s ON s.team_id = a.team_id
    JOIN dbo.Evaluation AS e ON e.submission_id = s.submission_id
    JOIN dbo.[User]     AS u ON u.user_id = e.evaluator_user_id
    WHERE e.risk_flag IN ('Yellow', 'Red')

    UNION ALL

    -- Rule 2: most recent milestone more than 15 points below the one before it
    SELECT team_id,
           milestone_id,
           CAST(CONCAT('Grade dropped by ', CAST(previous_grade - final_grade AS DECIMAL(5,2)),
                       ' points (', CAST(previous_grade AS DECIMAL(5,2)), ' to ',
                       CAST(final_grade AS DECIMAL(5,2)), ')') AS NVARCHAR(MAX))
    FROM grade_history
    WHERE recency = 1
      AND previous_grade - final_grade > 15
)
SELECT tm.team_name                                     AS team_name,
       COALESCE(advisor.full_name, N'Not assigned')     AS faculty_advisor,
       m.name                                           AS offending_milestone,
       CAST(ag.avg_grade AS DECIMAL(5,2))               AS current_average_grade,
       STRING_AGG(w.risk_note, N' | ') WITHIN GROUP (ORDER BY w.risk_note) AS risk_notes
FROM warnings             AS w
JOIN active_team          AS a       ON a.team_id = w.team_id
JOIN dbo.Team             AS tm      ON tm.team_id = w.team_id
JOIN dbo.Milestone        AS m       ON m.milestone_id = w.milestone_id
LEFT JOIN dbo.[User]      AS advisor ON advisor.user_id = a.advisor_user_id
LEFT JOIN average_grade   AS ag      ON ag.team_id = w.team_id
GROUP BY tm.team_name, advisor.full_name, m.name, m.hard_deadline, ag.avg_grade
ORDER BY current_average_grade, m.hard_deadline;
GO
