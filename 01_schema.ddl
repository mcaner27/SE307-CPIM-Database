/* =====================================================================================
   SE 307 Database Management Systems - Term Project Part 2
   File    : 01_schema.ddl
   System  : Capstone Project & Industry Marketplace (CPIM)
   DBMS    : Microsoft SQL Server 2017 or later (T-SQL)
   Purpose : Creates the CPIM database, 20 tables, all keys, CHECK / NOT NULL / UNIQUE
             constraints, referential actions, supporting indexes and the triggers for
             rules that span more than one row or table.

   How to run
     SSMS   : open the file and press F5. If SSMS shows the .ddl file as plain text, paste
              its content into a new query window.
     sqlcmd : sqlcmd -S localhost -E -i 01_schema.ddl
   The script is re-runnable: it drops the CPIM tables first and rebuilds them, so any
   data already in them is lost. Run order: 01_schema.ddl, 02_seed_data.sql, 03_queries.sql

   Contents
     0. Database and clean-up
     1. Stakeholders            : Company, [User], Academic_Term
     2. Skills                  : Skill, Student_Skill
     3. Teams                   : Team, Team_Membership
     4. Proposals               : Project_Proposal, Proposal_Revision, Proposal_Skill,
                                  Proposal_Review, Project_Liaison
     5. Bidding                 : Project_Bid
     6. Milestones and grading  : Milestone, Rubric_Criterion, Submission, Submission_File,
                                  Evaluation, Evaluation_Score, Student_Multiplier
     7. Indexes
     8. Triggers (cross-row and cross-table rules)

   Referential action policy (every foreign key below carries its own comment)
     * SQL Server has no RESTRICT keyword; NO ACTION is its equivalent: the parent row
       cannot be deleted while child rows still reference it.
     * ON DELETE CASCADE  : the child is a component of the parent and means nothing alone.
     * ON DELETE NO ACTION: the child is an academic, legal or audit record.
     * ON DELETE SET NULL : the link is optional and the child must survive without it.
     * ON UPDATE NO ACTION: parents use IDENTITY surrogate keys that never change. The one
       key part that is not an IDENTITY value (version_no) cascades to its skill list.
   ===================================================================================== */

/* =====================================================================================
   0. DATABASE AND CLEAN-UP
   ===================================================================================== */
IF DB_ID(N'CPIM') IS NULL
    CREATE DATABASE CPIM;
GO

USE CPIM;
GO

-- Both settings must be ON for filtered indexes (sqlcmd switches QUOTED_IDENTIFIER off).
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- [User] and Academic_Term reference each other, so that cycle is broken first.
IF OBJECT_ID(N'dbo.[User]', N'U') IS NOT NULL
    ALTER TABLE dbo.[User] DROP CONSTRAINT IF EXISTS FK_User_EnrolledTerm;
GO

-- Children first, parents last.
DROP TABLE IF EXISTS dbo.Student_Multiplier;
DROP TABLE IF EXISTS dbo.Evaluation_Score;
DROP TABLE IF EXISTS dbo.Evaluation;
DROP TABLE IF EXISTS dbo.Submission_File;
DROP TABLE IF EXISTS dbo.Submission;
DROP TABLE IF EXISTS dbo.Rubric_Criterion;
DROP TABLE IF EXISTS dbo.Milestone;
DROP TABLE IF EXISTS dbo.Project_Bid;
DROP TABLE IF EXISTS dbo.Project_Liaison;
DROP TABLE IF EXISTS dbo.Proposal_Review;
DROP TABLE IF EXISTS dbo.Proposal_Skill;
DROP TABLE IF EXISTS dbo.Proposal_Revision;
DROP TABLE IF EXISTS dbo.Project_Proposal;
DROP TABLE IF EXISTS dbo.Team_Membership;
DROP TABLE IF EXISTS dbo.Team;
DROP TABLE IF EXISTS dbo.Student_Skill;
DROP TABLE IF EXISTS dbo.Skill;
DROP TABLE IF EXISTS dbo.Academic_Term;
DROP TABLE IF EXISTS dbo.[User];
DROP TABLE IF EXISTS dbo.Company;
GO
DROP FUNCTION IF EXISTS dbo.fn_HasRole;
GO

/* =====================================================================================
   1. STAKEHOLDERS
   ===================================================================================== */

-- Corporate sponsors.
CREATE TABLE dbo.Company
(
    company_id        INT IDENTITY(1,1) NOT NULL,
    legal_name        NVARCHAR(150)     NOT NULL,
    business_reg_no   VARCHAR(50)       NOT NULL,
    hq_address        NVARCHAR(255)     NOT NULL,
    web_domain        VARCHAR(100)      NOT NULL,
    sponsorship_tier  VARCHAR(20)       NOT NULL,

    CONSTRAINT PK_Company           PRIMARY KEY (company_id),
    CONSTRAINT UQ_Company_RegNo     UNIQUE (business_reg_no),
    CONSTRAINT UQ_Company_WebDomain UNIQUE (web_domain),
    CONSTRAINT CK_Company_Tier      CHECK (sponsorship_tier IN ('Platinum', 'Gold', 'Startup', 'Non-Profit'))
);
GO

-- Single-table mapping of the Student / Faculty / Industry_Liaison / Course_Admin hierarchy.
-- The CHECK constraints make the specialization disjoint and total: each role must fill in
-- its own columns and must leave the columns of the other roles NULL.
CREATE TABLE dbo.[User]
(
    user_id            INT IDENTITY(1,1) NOT NULL,
    full_name          NVARCHAR(120)     NOT NULL,
    email              VARCHAR(120)      NOT NULL,
    password_hash      VARCHAR(255)      NOT NULL,
    user_role          VARCHAR(20)       NOT NULL,
    -- Student columns
    institutional_id   VARCHAR(30)       NULL,
    enrolled_term_id   INT               NULL,
    major              VARCHAR(80)       NULL,
    cumulative_gpa     DECIMAL(3,2)      NULL,
    graduation_track   VARCHAR(80)       NULL,
    skills_summary     NVARCHAR(MAX)     NULL,
    portfolio_url      VARCHAR(255)      NULL,
    -- Faculty columns
    department         VARCHAR(80)       NULL,
    advising_capacity  INT               NULL,
    is_coordinator     BIT               NOT NULL CONSTRAINT DF_User_IsCoordinator DEFAULT (0),
    -- Industry liaison columns
    company_id         INT               NULL,
    job_title          VARCHAR(80)       NULL,

    CONSTRAINT PK_User            PRIMARY KEY (user_id),
    CONSTRAINT UQ_User_Email      UNIQUE (email),
    CONSTRAINT CK_User_Email      CHECK (email LIKE '%_@_%._%'),
    CONSTRAINT CK_User_Role       CHECK (user_role IN ('Student', 'Faculty', 'Industry_Liaison', 'Course_Admin')),
    CONSTRAINT CK_User_GPA        CHECK (cumulative_gpa BETWEEN 0.00 AND 4.00),
    CONSTRAINT CK_User_Capacity   CHECK (advising_capacity BETWEEN 0 AND 10),
    CONSTRAINT CK_User_StudentColumns CHECK
    (
        (user_role =  'Student' AND institutional_id IS NOT NULL AND enrolled_term_id IS NOT NULL
                                AND major IS NOT NULL AND cumulative_gpa IS NOT NULL)
     OR (user_role <> 'Student' AND institutional_id IS NULL AND enrolled_term_id IS NULL
                                AND major IS NULL AND cumulative_gpa IS NULL AND graduation_track IS NULL
                                AND skills_summary IS NULL AND portfolio_url IS NULL)
    ),
    CONSTRAINT CK_User_FacultyColumns CHECK
    (
        (user_role =  'Faculty' AND department IS NOT NULL AND advising_capacity IS NOT NULL)
     OR (user_role <> 'Faculty' AND department IS NULL AND advising_capacity IS NULL AND is_coordinator = 0)
    ),
    CONSTRAINT CK_User_LiaisonColumns CHECK
    (
        (user_role =  'Industry_Liaison' AND company_id IS NOT NULL AND job_title IS NOT NULL)
     OR (user_role <> 'Industry_Liaison' AND company_id IS NULL AND job_title IS NULL)
    ),

    -- NO ACTION: a company with registered liaisons has project history and must not disappear.
    CONSTRAINT FK_User_Company FOREIGN KEY (company_id)
        REFERENCES dbo.Company (company_id)
        ON DELETE NO ACTION ON UPDATE NO ACTION
);
GO

-- Lets a CHECK constraint confirm that a foreign key points to a user with the correct role.
-- This closes the trade-off of single-table inheritance noted in Part 1, Section 4.1.
CREATE FUNCTION dbo.fn_HasRole (@user_id INT, @role VARCHAR(20))
RETURNS BIT
AS
BEGIN
    DECLARE @result BIT = 0;

    IF EXISTS (SELECT 1 FROM dbo.[User] WHERE user_id = @user_id AND user_role = @role)
        SET @result = 1;

    RETURN @result;
END;
GO

-- Semesters and their system-enforced deadlines.
CREATE TABLE dbo.Academic_Term
(
    term_id              INT IDENTITY(1,1) NOT NULL,
    academic_year        VARCHAR(15)       NOT NULL,
    semester             VARCHAR(10)       NOT NULL,
    start_date           DATE              NOT NULL,   -- Part 2 addition: identifies the current academic year
    end_date             DATE              NOT NULL,   -- Part 2 addition
    proposal_deadline    DATETIME2(0)      NOT NULL,
    bidding_deadline     DATETIME2(0)      NOT NULL,
    created_by_admin_id  INT               NOT NULL,

    CONSTRAINT PK_Academic_Term          PRIMARY KEY (term_id),
    CONSTRAINT UQ_Term_YearSemester      UNIQUE (academic_year, semester),
    CONSTRAINT CK_Term_AcademicYear      CHECK (academic_year LIKE '20[0-9][0-9]/[0-9][0-9]'),
    CONSTRAINT CK_Term_Semester          CHECK (semester IN ('Fall', 'Spring')),
    CONSTRAINT CK_Term_Dates             CHECK (start_date < end_date),
    CONSTRAINT CK_Term_DeadlineOrder     CHECK (proposal_deadline < bidding_deadline),
    CONSTRAINT CK_Term_CreatorIsAdmin    CHECK (dbo.fn_HasRole(created_by_admin_id, 'Course_Admin') = 1),

    -- NO ACTION: keeps a record of the administrator who configured the term.
    CONSTRAINT FK_Term_Admin FOREIGN KEY (created_by_admin_id)
        REFERENCES dbo.[User] (user_id)
        ON DELETE NO ACTION ON UPDATE NO ACTION
);
GO

-- NO ACTION: a term cannot be deleted while students are enrolled in it.
-- Added with ALTER TABLE because [User] and Academic_Term reference each other.
ALTER TABLE dbo.[User] ADD CONSTRAINT FK_User_EnrolledTerm FOREIGN KEY (enrolled_term_id)
    REFERENCES dbo.Academic_Term (term_id)
    ON DELETE NO ACTION ON UPDATE NO ACTION;
GO

/* =====================================================================================
   2. SKILLS (Part 2 addition: one controlled vocabulary for demand and supply)
   ===================================================================================== */
CREATE TABLE dbo.Skill
(
    skill_id        INT IDENTITY(1,1) NOT NULL,
    skill_name      VARCHAR(80)       NOT NULL,
    skill_category  VARCHAR(40)       NOT NULL,

    CONSTRAINT PK_Skill           PRIMARY KEY (skill_id),
    CONSTRAINT UQ_Skill_Name      UNIQUE (skill_name),
    CONSTRAINT CK_Skill_NameFilled CHECK (LEN(LTRIM(skill_name)) > 0)
);
GO

CREATE TABLE dbo.Student_Skill
(
    student_id         INT         NOT NULL,
    skill_id           INT         NOT NULL,
    proficiency_level  VARCHAR(15) NOT NULL,

    CONSTRAINT PK_Student_Skill             PRIMARY KEY (student_id, skill_id),
    CONSTRAINT CK_StudentSkill_Level        CHECK (proficiency_level IN ('Beginner', 'Intermediate', 'Advanced')),
    CONSTRAINT CK_StudentSkill_IsStudent    CHECK (dbo.fn_HasRole(student_id, 'Student') = 1),

    -- CASCADE: a skill profile is part of the student record and is meaningless without it.
    CONSTRAINT FK_StudentSkill_Student FOREIGN KEY (student_id)
        REFERENCES dbo.[User] (user_id)
        ON DELETE CASCADE ON UPDATE NO ACTION,
    -- NO ACTION: a skill in use must be merged or reassigned first, otherwise supply figures shrink silently.
    CONSTRAINT FK_StudentSkill_Skill FOREIGN KEY (skill_id)
        REFERENCES dbo.Skill (skill_id)
        ON DELETE NO ACTION ON UPDATE NO ACTION
);
GO

/* =====================================================================================
   3. TEAMS
   ===================================================================================== */
CREATE TABLE dbo.Team
(
    team_id          INT IDENTITY(1,1) NOT NULL,
    team_name        NVARCHAR(100)     NOT NULL,
    term_id          INT               NOT NULL,
    lead_student_id  INT               NOT NULL,
    created_at       DATETIME2(0)      NOT NULL CONSTRAINT DF_Team_CreatedAt DEFAULT (SYSDATETIME()),

    CONSTRAINT PK_Team                PRIMARY KEY (team_id),
    CONSTRAINT UQ_Team_NamePerTerm    UNIQUE (team_name, term_id),
    CONSTRAINT CK_Team_LeadIsStudent  CHECK (dbo.fn_HasRole(lead_student_id, 'Student') = 1),

    -- NO ACTION: a term that has teams is part of the academic history.
    CONSTRAINT FK_Team_Term FOREIGN KEY (term_id)
        REFERENCES dbo.Academic_Term (term_id)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    -- NO ACTION: a team must name a new lead before the current lead can be removed.
    CONSTRAINT FK_Team_LeadStudent FOREIGN KEY (lead_student_id)
        REFERENCES dbo.[User] (user_id)
        ON DELETE NO ACTION ON UPDATE NO ACTION
);
GO

-- Upper bound of the team size, enforced declaratively:
--   every accepted member occupies one seat, seat_no must be between 1 and 5
--   (CK_Membership_SeatRange), and a seat can be used once per team (UX_Membership_Seat).
--   A 6th accepted member therefore has no legal seat. Unlike a row-counting trigger, this
--   also holds when two members accept at the same moment.
-- Lower bound (3 members): needed before a team can bid or receive a project, see triggers.
CREATE TABLE dbo.Team_Membership
(
    team_id            INT           NOT NULL,
    student_id         INT           NOT NULL,
    invitation_status  VARCHAR(20)   NOT NULL CONSTRAINT DF_Membership_Status DEFAULT ('Pending'),
    seat_no            INT           NULL,        -- Part 2 addition: 1-5 for accepted members, otherwise NULL
    team_role          VARCHAR(60)   NULL,
    invited_at         DATETIME2(0)  NOT NULL CONSTRAINT DF_Membership_InvitedAt DEFAULT (SYSDATETIME()),
    responded_at       DATETIME2(0)  NULL,

    CONSTRAINT PK_Team_Membership         PRIMARY KEY (team_id, student_id),
    CONSTRAINT CK_Membership_Status       CHECK (invitation_status IN ('Pending', 'Accepted', 'Declined')),
    CONSTRAINT CK_Membership_SeatRange    CHECK (seat_no BETWEEN 1 AND 5),
    CONSTRAINT CK_Membership_SeatStatus   CHECK
    (
        (invitation_status =  'Accepted' AND seat_no IS NOT NULL)
     OR (invitation_status <> 'Accepted' AND seat_no IS NULL)
    ),
    CONSTRAINT CK_Membership_Response     CHECK
    (
        (invitation_status =  'Pending' AND responded_at IS NULL)
     OR (invitation_status <> 'Pending' AND responded_at IS NOT NULL AND responded_at >= invited_at)
    ),
    CONSTRAINT CK_Membership_IsStudent    CHECK (dbo.fn_HasRole(student_id, 'Student') = 1),

    -- CASCADE: invitations and memberships only exist inside their team.
    CONSTRAINT FK_Membership_Team FOREIGN KEY (team_id)
        REFERENCES dbo.Team (team_id)
        ON DELETE CASCADE ON UPDATE NO ACTION,
    -- NO ACTION: deleting a student must not silently shrink a team below its minimum size.
    CONSTRAINT FK_Membership_Student FOREIGN KEY (student_id)
        REFERENCES dbo.[User] (user_id)
        ON DELETE NO ACTION ON UPDATE NO ACTION
);
GO

/* =====================================================================================
   4. PROPOSALS
   ===================================================================================== */

-- Proposal header. The 1:1 allocation to a team is embedded here, as decided in Part 1.
-- Life cycle: Pending_Review -> Revisions_Requested / Rejected / Approved -> Active -> Completed
CREATE TABLE dbo.Project_Proposal
(
    proposal_id           INT IDENTITY(1,1) NOT NULL,
    term_id               INT               NOT NULL,
    submitted_by_user_id  INT               NOT NULL,
    company_id            INT               NULL,      -- NULL = internal faculty research project
    status                VARCHAR(30)       NOT NULL CONSTRAINT DF_Proposal_Status DEFAULT ('Pending_Review'),
    approved_by_user_id   INT               NULL,
    assigned_team_id      INT               NULL,
    advisor_user_id       INT               NULL,
    is_manual_override    BIT               NOT NULL CONSTRAINT DF_Proposal_ManualOverride DEFAULT (0),
    workspace_url         VARCHAR(255)      NULL,
    allocated_at          DATETIME2(0)      NULL,

    CONSTRAINT PK_Project_Proposal     PRIMARY KEY (proposal_id),
    CONSTRAINT CK_Proposal_Status      CHECK (status IN ('Pending_Review', 'Revisions_Requested', 'Approved',
                                                         'Rejected', 'Active', 'Completed')),
    -- An approver is recorded if and only if the proposal has passed the vetting stage.
    CONSTRAINT CK_Proposal_Approval    CHECK
    (
        (status IN ('Approved', 'Active', 'Completed') AND approved_by_user_id IS NOT NULL)
     OR (status IN ('Pending_Review', 'Revisions_Requested', 'Rejected') AND approved_by_user_id IS NULL)
    ),
    -- Allocation columns are filled in if and only if the project is allocated.
    CONSTRAINT CK_Proposal_Allocation  CHECK
    (
        (status IN ('Active', 'Completed') AND assigned_team_id IS NOT NULL
             AND workspace_url IS NOT NULL AND allocated_at IS NOT NULL)
     OR (status NOT IN ('Active', 'Completed') AND assigned_team_id IS NULL AND advisor_user_id IS NULL
             AND workspace_url IS NULL AND allocated_at IS NULL AND is_manual_override = 0)
    ),
    -- Sponsors submit for their company; faculty members submit internal research projects.
    CONSTRAINT CK_Proposal_Submitter   CHECK
    (
        (company_id IS NOT NULL AND dbo.fn_HasRole(submitted_by_user_id, 'Industry_Liaison') = 1)
     OR (company_id IS NULL     AND dbo.fn_HasRole(submitted_by_user_id, 'Faculty') = 1)
    ),
    CONSTRAINT CK_Proposal_ApproverIsFaculty CHECK
        (approved_by_user_id IS NULL OR dbo.fn_HasRole(approved_by_user_id, 'Faculty') = 1),
    CONSTRAINT CK_Proposal_AdvisorIsFaculty  CHECK
        (advisor_user_id IS NULL OR dbo.fn_HasRole(advisor_user_id, 'Faculty') = 1),

    -- NO ACTION: proposals are kept as the history of their term.
    CONSTRAINT FK_Proposal_Term FOREIGN KEY (term_id)
        REFERENCES dbo.Academic_Term (term_id)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    -- NO ACTION: the submitter is the legal contact of the proposal.
    CONSTRAINT FK_Proposal_Submitter FOREIGN KEY (submitted_by_user_id)
        REFERENCES dbo.[User] (user_id)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    -- NO ACTION: a sponsor with proposals cannot be removed (NDA / IP obligations).
    CONSTRAINT FK_Proposal_Company FOREIGN KEY (company_id)
        REFERENCES dbo.Company (company_id)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    -- NO ACTION: the approval signature is an audit record.
    CONSTRAINT FK_Proposal_Approver FOREIGN KEY (approved_by_user_id)
        REFERENCES dbo.[User] (user_id)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    -- NO ACTION: the coordinator must withdraw the allocation before the team can be deleted.
    CONSTRAINT FK_Proposal_AssignedTeam FOREIGN KEY (assigned_team_id)
        REFERENCES dbo.Team (team_id)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    -- SET NULL: if an advisor's account is removed, the project and its team continue and
    -- the project waits for a new advisor.
    CONSTRAINT FK_Proposal_Advisor FOREIGN KEY (advisor_user_id)
        REFERENCES dbo.[User] (user_id)
        ON DELETE SET NULL ON UPDATE NO ACTION
);
GO

-- Weak entity: full version history of each proposal.
CREATE TABLE dbo.Proposal_Revision
(
    proposal_id            INT            NOT NULL,
    version_no             INT            NOT NULL,
    title                  NVARCHAR(200)  NOT NULL,
    executive_abstract     NVARCHAR(MAX)  NOT NULL,
    technical_problem      NVARCHAR(MAX)  NOT NULL,
    expected_deliverables  NVARCHAR(MAX)  NOT NULL,
    target_budget          DECIMAL(10,2)  NULL,
    legal_constraints      NVARCHAR(255)  NULL,
    provided_resources     NVARCHAR(MAX)  NULL,
    created_at             DATETIME2(0)   NOT NULL CONSTRAINT DF_Revision_CreatedAt DEFAULT (SYSDATETIME()),

    CONSTRAINT PK_Proposal_Revision   PRIMARY KEY (proposal_id, version_no),
    CONSTRAINT CK_Revision_VersionNo  CHECK (version_no >= 1),
    CONSTRAINT CK_Revision_Budget     CHECK (target_budget >= 0),

    -- CASCADE: a version cannot exist without its proposal. Reviewed versions stay protected,
    -- because FK_Review_Revision (NO ACTION) blocks the delete.
    CONSTRAINT FK_Revision_Proposal FOREIGN KEY (proposal_id)
        REFERENCES dbo.Project_Proposal (proposal_id)
        ON DELETE CASCADE ON UPDATE NO ACTION
);
GO

-- Weak entity: skills requested by one version of a proposal (demand side of Query 7).
CREATE TABLE dbo.Proposal_Skill
(
    proposal_id        INT          NOT NULL,
    version_no         INT          NOT NULL,
    skill_id           INT          NOT NULL,     -- Part 2 change: was free-text skill_name
    requirement_level  VARCHAR(10)  NOT NULL,

    CONSTRAINT PK_Proposal_Skill        PRIMARY KEY (proposal_id, version_no, skill_id),
    CONSTRAINT CK_ProposalSkill_Level   CHECK (requirement_level IN ('Required', 'Preferred')),

    -- CASCADE on both: the skill list belongs to its version and follows it if it is renumbered.
    CONSTRAINT FK_ProposalSkill_Revision FOREIGN KEY (proposal_id, version_no)
        REFERENCES dbo.Proposal_Revision (proposal_id, version_no)
        ON DELETE CASCADE ON UPDATE CASCADE,
    -- NO ACTION: a skill requested by a project cannot be dropped from the vocabulary.
    CONSTRAINT FK_ProposalSkill_Skill FOREIGN KEY (skill_id)
        REFERENCES dbo.Skill (skill_id)
        ON DELETE NO ACTION ON UPDATE NO ACTION
);
GO

-- Faculty review of one exact proposal version. Scores use a 0-10 scale.
CREATE TABLE dbo.Proposal_Review
(
    review_id                INT IDENTITY(1,1) NOT NULL,
    proposal_id              INT               NOT NULL,
    version_no               INT               NOT NULL,
    reviewer_user_id         INT               NOT NULL,
    technical_depth_score    DECIMAL(4,2)      NOT NULL,
    feasibility_score        DECIMAL(4,2)      NOT NULL,
    educational_value_score  DECIMAL(4,2)      NOT NULL,
    recommendation           VARCHAR(25)       NOT NULL,
    written_feedback         NVARCHAR(MAX)     NOT NULL,
    reviewed_at              DATETIME2(0)      NOT NULL CONSTRAINT DF_Review_ReviewedAt DEFAULT (SYSDATETIME()),

    CONSTRAINT PK_Proposal_Review          PRIMARY KEY (review_id),
    CONSTRAINT UQ_Review_OncePerReviewer   UNIQUE (proposal_id, version_no, reviewer_user_id),
    CONSTRAINT CK_Review_Scores            CHECK (technical_depth_score   BETWEEN 0 AND 10
                                              AND feasibility_score       BETWEEN 0 AND 10
                                              AND educational_value_score BETWEEN 0 AND 10),
    CONSTRAINT CK_Review_Recommendation    CHECK (recommendation IN ('Approve', 'Request_Revisions', 'Reject')),
    CONSTRAINT CK_Review_ReviewerIsFaculty CHECK (dbo.fn_HasRole(reviewer_user_id, 'Faculty') = 1),

    -- NO ACTION on both: a review is an audit record tied to the exact version that was read.
    CONSTRAINT FK_Review_Revision FOREIGN KEY (proposal_id, version_no)
        REFERENCES dbo.Proposal_Revision (proposal_id, version_no)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    -- NO ACTION: keeps the identity of the reviewer.
    CONSTRAINT FK_Review_Reviewer FOREIGN KEY (reviewer_user_id)
        REFERENCES dbo.[User] (user_id)
        ON DELETE NO ACTION ON UPDATE NO ACTION
);
GO

-- Liaisons working on a project. is_primary_evaluator marks the primary liaison, who is the
-- public contact of the project and grades the industry track (at most one, see section 7).
CREATE TABLE dbo.Project_Liaison
(
    proposal_id           INT          NOT NULL,
    liaison_user_id       INT          NOT NULL,
    liaison_role          VARCHAR(40)  NOT NULL,
    is_primary_evaluator  BIT          NOT NULL CONSTRAINT DF_ProjectLiaison_Primary DEFAULT (0),

    CONSTRAINT PK_Project_Liaison           PRIMARY KEY (proposal_id, liaison_user_id),
    CONSTRAINT CK_ProjectLiaison_IsLiaison  CHECK (dbo.fn_HasRole(liaison_user_id, 'Industry_Liaison') = 1),

    -- CASCADE: an assignment has no meaning without its project.
    CONSTRAINT FK_ProjectLiaison_Proposal FOREIGN KEY (proposal_id)
        REFERENCES dbo.Project_Proposal (proposal_id)
        ON DELETE CASCADE ON UPDATE NO ACTION,
    -- NO ACTION: a liaison who represents a project must be replaced before removal.
    CONSTRAINT FK_ProjectLiaison_Liaison FOREIGN KEY (liaison_user_id)
        REFERENCES dbo.[User] (user_id)
        ON DELETE NO ACTION ON UPDATE NO ACTION
);
GO

/* =====================================================================================
   5. BIDDING
   ===================================================================================== */

-- priority_rank 1-5 plus UNIQUE (team_id, priority_rank) limits every team to five bids.
-- The minimum of three bids is checked when a project is allocated (trigger in section 8).
CREATE TABLE dbo.Project_Bid
(
    team_id          INT            NOT NULL,
    proposal_id      INT            NOT NULL,
    priority_rank    INT            NOT NULL,
    pitch_statement  NVARCHAR(MAX)  NOT NULL,
    nda_ip_agreed    BIT            NOT NULL CONSTRAINT DF_Bid_NdaAgreed DEFAULT (0),
    updated_at       DATETIME2(0)   NOT NULL CONSTRAINT DF_Bid_UpdatedAt DEFAULT (SYSDATETIME()),

    CONSTRAINT PK_Project_Bid         PRIMARY KEY (team_id, proposal_id),
    CONSTRAINT UQ_Bid_RankPerTeam     UNIQUE (team_id, priority_rank),
    CONSTRAINT CK_Bid_PriorityRank    CHECK (priority_rank BETWEEN 1 AND 5),
    CONSTRAINT CK_Bid_PitchFilled     CHECK (LEN(LTRIM(pitch_statement)) > 0),

    -- CASCADE: the preference list belongs to the team and is withdrawn with it.
    CONSTRAINT FK_Bid_Team FOREIGN KEY (team_id)
        REFERENCES dbo.Team (team_id)
        ON DELETE CASCADE ON UPDATE NO ACTION,
    -- NO ACTION: a project that teams have ranked cannot vanish from their preference lists.
    CONSTRAINT FK_Bid_Proposal FOREIGN KEY (proposal_id)
        REFERENCES dbo.Project_Proposal (proposal_id)
        ON DELETE NO ACTION ON UPDATE NO ACTION
);
GO

/* =====================================================================================
   6. MILESTONES AND GRADING
   ===================================================================================== */
CREATE TABLE dbo.Milestone
(
    milestone_id              INT IDENTITY(1,1) NOT NULL,
    term_id                   INT               NOT NULL,
    name                      VARCHAR(120)      NOT NULL,
    description               NVARCHAR(MAX)     NOT NULL,
    open_date                 DATETIME2(0)      NOT NULL,
    hard_deadline             DATETIME2(0)      NOT NULL,
    late_penalty_pct_per_day  DECIMAL(5,2)      NOT NULL,
    final_grade_weight_pct    DECIMAL(5,2)      NOT NULL,
    faculty_eval_weight_pct   DECIMAL(5,2)      NOT NULL CONSTRAINT DF_Milestone_FacultyWeight  DEFAULT (60),
    industry_eval_weight_pct  DECIMAL(5,2)      NOT NULL CONSTRAINT DF_Milestone_IndustryWeight DEFAULT (40),
    created_by_admin_id       INT               NOT NULL,

    CONSTRAINT PK_Milestone                 PRIMARY KEY (milestone_id),
    CONSTRAINT UQ_Milestone_NamePerTerm     UNIQUE (term_id, name),
    CONSTRAINT CK_Milestone_Dates           CHECK (open_date < hard_deadline),
    CONSTRAINT CK_Milestone_Penalty         CHECK (late_penalty_pct_per_day BETWEEN 0 AND 100),
    CONSTRAINT CK_Milestone_FinalWeight     CHECK (final_grade_weight_pct > 0 AND final_grade_weight_pct <= 100),
    CONSTRAINT CK_Milestone_TrackWeights    CHECK (faculty_eval_weight_pct  BETWEEN 0 AND 100
                                               AND industry_eval_weight_pct BETWEEN 0 AND 100
                                               AND faculty_eval_weight_pct + industry_eval_weight_pct = 100),
    CONSTRAINT CK_Milestone_CreatorIsAdmin  CHECK (dbo.fn_HasRole(created_by_admin_id, 'Course_Admin') = 1),

    -- NO ACTION: milestones carry grades, so their term must stay.
    CONSTRAINT FK_Milestone_Term FOREIGN KEY (term_id)
        REFERENCES dbo.Academic_Term (term_id)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    -- NO ACTION: keeps a record of the administrator who configured the milestone.
    CONSTRAINT FK_Milestone_Admin FOREIGN KEY (created_by_admin_id)
        REFERENCES dbo.[User] (user_id)
        ON DELETE NO ACTION ON UPDATE NO ACTION
);
GO

CREATE TABLE dbo.Rubric_Criterion
(
    criterion_id     INT IDENTITY(1,1) NOT NULL,
    milestone_id     INT               NOT NULL,
    criterion_name   VARCHAR(120)      NOT NULL,
    max_points       DECIMAL(5,2)      NOT NULL,
    weight_pct       DECIMAL(5,2)      NOT NULL,   -- weight inside the evaluator track
    evaluator_track  VARCHAR(20)       NOT NULL,

    CONSTRAINT PK_Rubric_Criterion      PRIMARY KEY (criterion_id),
    CONSTRAINT UQ_Criterion_Name        UNIQUE (milestone_id, evaluator_track, criterion_name),
    CONSTRAINT CK_Criterion_MaxPoints   CHECK (max_points > 0 AND max_points <= 100),
    CONSTRAINT CK_Criterion_Weight      CHECK (weight_pct > 0 AND weight_pct <= 100),
    CONSTRAINT CK_Criterion_Track       CHECK (evaluator_track IN ('Faculty', 'Industry')),

    -- CASCADE: a rubric line belongs to its milestone. Once it has been used for grading,
    -- FK_Score_Criterion (NO ACTION) blocks the delete.
    CONSTRAINT FK_Criterion_Milestone FOREIGN KEY (milestone_id)
        REFERENCES dbo.Milestone (milestone_id)
        ON DELETE CASCADE ON UPDATE NO ACTION
);
GO

-- is_late and days_overdue are written by trg_Submission_Rules, never by the client.
CREATE TABLE dbo.Submission
(
    submission_id           INT IDENTITY(1,1) NOT NULL,
    team_id                 INT               NOT NULL,
    milestone_id            INT               NOT NULL,
    version_no              INT               NOT NULL CONSTRAINT DF_Submission_Version DEFAULT (1),
    uploaded_by_student_id  INT               NOT NULL,
    code_repo_url           VARCHAR(255)      NULL,
    demo_video_url          VARCHAR(255)      NULL,
    submitted_at            DATETIME2(0)      NOT NULL CONSTRAINT DF_Submission_SubmittedAt DEFAULT (SYSDATETIME()),
    is_late                 BIT               NOT NULL CONSTRAINT DF_Submission_IsLate      DEFAULT (0),
    days_overdue            INT               NOT NULL CONSTRAINT DF_Submission_DaysOverdue DEFAULT (0),

    CONSTRAINT PK_Submission                PRIMARY KEY (submission_id),
    CONSTRAINT UQ_Submission_Version        UNIQUE (team_id, milestone_id, version_no),
    CONSTRAINT CK_Submission_VersionNo      CHECK (version_no >= 1),
    CONSTRAINT CK_Submission_Lateness       CHECK ((is_late = 0 AND days_overdue = 0)
                                                OR (is_late = 1 AND days_overdue >= 1)),
    CONSTRAINT CK_Submission_UploaderIsStudent CHECK (dbo.fn_HasRole(uploaded_by_student_id, 'Student') = 1),

    -- NO ACTION: delivered work is an academic record and outlives any clean-up of teams.
    CONSTRAINT FK_Submission_Team FOREIGN KEY (team_id)
        REFERENCES dbo.Team (team_id)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    -- NO ACTION: a milestone with submissions cannot be deleted.
    CONSTRAINT FK_Submission_Milestone FOREIGN KEY (milestone_id)
        REFERENCES dbo.Milestone (milestone_id)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    -- NO ACTION: keeps a record of who uploaded the work.
    CONSTRAINT FK_Submission_Uploader FOREIGN KEY (uploaded_by_student_id)
        REFERENCES dbo.[User] (user_id)
        ON DELETE NO ACTION ON UPDATE NO ACTION
);
GO

CREATE TABLE dbo.Submission_File
(
    submission_id  INT            NOT NULL,
    file_seq       INT            NOT NULL,
    file_name      NVARCHAR(200)  NOT NULL,
    file_url       VARCHAR(255)   NOT NULL,
    file_type      VARCHAR(30)    NOT NULL,

    CONSTRAINT PK_Submission_File  PRIMARY KEY (submission_id, file_seq),
    CONSTRAINT CK_File_Seq         CHECK (file_seq >= 1),

    -- CASCADE: a file entry is a component of its submission.
    CONSTRAINT FK_File_Submission FOREIGN KEY (submission_id)
        REFERENCES dbo.Submission (submission_id)
        ON DELETE CASCADE ON UPDATE NO ACTION
);
GO

CREATE TABLE dbo.Evaluation
(
    evaluation_id      INT IDENTITY(1,1) NOT NULL,
    submission_id      INT               NOT NULL,
    evaluator_user_id  INT               NOT NULL,
    overall_comment    NVARCHAR(MAX)     NOT NULL,
    risk_flag          VARCHAR(10)       NULL,       -- Green, Yellow, Red or NULL (not assessed)
    risk_notes         NVARCHAR(500)     NULL,       -- Part 2 addition: reason behind a Yellow / Red flag
    evaluated_at       DATETIME2(0)      NOT NULL CONSTRAINT DF_Evaluation_EvaluatedAt DEFAULT (SYSDATETIME()),

    CONSTRAINT PK_Evaluation                 PRIMARY KEY (evaluation_id),
    CONSTRAINT UQ_Evaluation_OncePerPerson   UNIQUE (submission_id, evaluator_user_id),
    CONSTRAINT CK_Evaluation_RiskFlag        CHECK (risk_flag IN ('Green', 'Yellow', 'Red')),
    -- A warning without an explanation is useless to the early warning monitor (Query 8).
    CONSTRAINT CK_Evaluation_RiskNotes       CHECK (risk_flag IS NULL OR risk_flag = 'Green' OR risk_notes IS NOT NULL),
    CONSTRAINT CK_Evaluation_EvaluatorRole   CHECK (dbo.fn_HasRole(evaluator_user_id, 'Faculty') = 1
                                                 OR dbo.fn_HasRole(evaluator_user_id, 'Industry_Liaison') = 1),

    -- NO ACTION: a graded submission cannot be deleted, so grades never disappear.
    CONSTRAINT FK_Evaluation_Submission FOREIGN KEY (submission_id)
        REFERENCES dbo.Submission (submission_id)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    -- NO ACTION: the grader must remain identifiable in case of an appeal.
    CONSTRAINT FK_Evaluation_Evaluator FOREIGN KEY (evaluator_user_id)
        REFERENCES dbo.[User] (user_id)
        ON DELETE NO ACTION ON UPDATE NO ACTION
);
GO

CREATE TABLE dbo.Evaluation_Score
(
    evaluation_id       INT            NOT NULL,
    criterion_id        INT            NOT NULL,
    score               DECIMAL(5,2)   NOT NULL,
    criterion_feedback  NVARCHAR(MAX)  NULL,

    CONSTRAINT PK_Evaluation_Score  PRIMARY KEY (evaluation_id, criterion_id),
    -- The tighter limit (score <= max_points of the criterion) needs another table: see triggers.
    CONSTRAINT CK_Score_Range       CHECK (score BETWEEN 0 AND 100),

    -- CASCADE: criterion scores are the lines of one evaluation form.
    CONSTRAINT FK_Score_Evaluation FOREIGN KEY (evaluation_id)
        REFERENCES dbo.Evaluation (evaluation_id)
        ON DELETE CASCADE ON UPDATE NO ACTION,
    -- NO ACTION: a rubric line that has been used for grading is frozen.
    CONSTRAINT FK_Score_Criterion FOREIGN KEY (criterion_id)
        REFERENCES dbo.Rubric_Criterion (criterion_id)
        ON DELETE NO ACTION ON UPDATE NO ACTION
);
GO

CREATE TABLE dbo.Student_Multiplier
(
    evaluation_id           INT           NOT NULL,
    student_id              INT           NOT NULL,
    performance_multiplier  DECIMAL(4,2)  NOT NULL CONSTRAINT DF_Multiplier_Value DEFAULT (1.00),

    CONSTRAINT PK_Student_Multiplier  PRIMARY KEY (evaluation_id, student_id),
    CONSTRAINT CK_Multiplier_Range    CHECK (performance_multiplier BETWEEN 0.50 AND 1.20),

    -- CASCADE: multipliers are part of one evaluation form.
    CONSTRAINT FK_Multiplier_Evaluation FOREIGN KEY (evaluation_id)
        REFERENCES dbo.Evaluation (evaluation_id)
        ON DELETE CASCADE ON UPDATE NO ACTION,
    -- NO ACTION: a student with individual grading data cannot be deleted.
    CONSTRAINT FK_Multiplier_Student FOREIGN KEY (student_id)
        REFERENCES dbo.[User] (user_id)
        ON DELETE NO ACTION ON UPDATE NO ACTION
);
GO

/* =====================================================================================
   7. INDEXES
   ===================================================================================== */

-- 7.1 Conditional uniqueness. A plain UNIQUE constraint in SQL Server accepts only ONE NULL,
--     so nullable candidate keys from Part 1 are implemented as filtered unique indexes.
CREATE UNIQUE INDEX UX_User_InstitutionalId  ON dbo.[User] (institutional_id)            WHERE institutional_id IS NOT NULL;
CREATE UNIQUE INDEX UX_Proposal_AssignedTeam ON dbo.Project_Proposal (assigned_team_id)  WHERE assigned_team_id IS NOT NULL;  -- 1:1 allocation
CREATE UNIQUE INDEX UX_Membership_Seat       ON dbo.Team_Membership (team_id, seat_no)   WHERE seat_no IS NOT NULL;           -- max. 5 members
CREATE UNIQUE INDEX UX_ProjectLiaison_Primary ON dbo.Project_Liaison (proposal_id)       WHERE is_primary_evaluator = 1;      -- one primary liaison
GO

-- 7.2 Foreign key columns used by the joins in 03_queries.sql (SQL Server does not index them itself).
CREATE INDEX IX_Proposal_TermStatus    ON dbo.Project_Proposal (term_id, status);
CREATE INDEX IX_Proposal_Advisor       ON dbo.Project_Proposal (advisor_user_id);
CREATE INDEX IX_Bid_Proposal           ON dbo.Project_Bid (proposal_id);
CREATE INDEX IX_ProposalSkill_Skill    ON dbo.Proposal_Skill (skill_id);
CREATE INDEX IX_StudentSkill_Skill     ON dbo.Student_Skill (skill_id);
CREATE INDEX IX_Membership_Student     ON dbo.Team_Membership (student_id);
CREATE INDEX IX_Submission_Milestone   ON dbo.Submission (milestone_id);
CREATE INDEX IX_Score_Criterion        ON dbo.Evaluation_Score (criterion_id);
GO

/* =====================================================================================
   8. TRIGGERS
   Only rules that a CHECK constraint cannot express, because they compare several rows or
   tables (Part 1, Section 4.8). Every trigger is set-based, so multi-row statements are
   validated as a whole. THROW inside a trigger rolls the offending statement back.
   ===================================================================================== */

-- 8.1 The role of a user is fixed: changing it would invalidate the role CHECKs elsewhere.
CREATE TRIGGER dbo.trg_User_RoleIsFixed ON dbo.[User]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1
               FROM inserted AS i
               JOIN deleted  AS d ON d.user_id = i.user_id
               WHERE d.user_role <> i.user_role)
        THROW 50001, 'The role of an existing user cannot be changed.', 1;
END;
GO

-- 8.2 Proposal approval, allocation and advising capacity.
CREATE TRIGGER dbo.trg_Proposal_Rules ON dbo.Project_Proposal
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- a) Approval needs the signature of a Course Coordinator.
    IF EXISTS (SELECT 1
               FROM inserted AS i
               JOIN dbo.[User] AS u ON u.user_id = i.approved_by_user_id
               WHERE u.is_coordinator = 0)
        THROW 50002, 'Only a Course Coordinator can approve a proposal.', 1;

    -- b) A proposal that becomes approved needs at least two reviews of its latest version.
    IF EXISTS (SELECT 1
               FROM inserted AS i
               LEFT JOIN deleted AS d ON d.proposal_id = i.proposal_id
               WHERE i.approved_by_user_id IS NOT NULL
                 AND d.approved_by_user_id IS NULL
                 AND (SELECT COUNT(*)
                      FROM dbo.Proposal_Review AS r
                      WHERE r.proposal_id = i.proposal_id
                        AND r.version_no = (SELECT MAX(v.version_no)
                                            FROM dbo.Proposal_Revision AS v
                                            WHERE v.proposal_id = i.proposal_id)) < 2)
        THROW 50003, 'A proposal needs at least two faculty reviews of its latest version before approval.', 1;

    -- c) Rules for a new or changed allocation.
    IF EXISTS (SELECT 1
               FROM inserted AS i
               JOIN dbo.Team AS t ON t.team_id = i.assigned_team_id
               LEFT JOIN deleted AS d ON d.proposal_id = i.proposal_id
               WHERE (d.assigned_team_id IS NULL OR d.assigned_team_id <> i.assigned_team_id)
                 AND (   t.term_id <> i.term_id
                      OR i.advisor_user_id IS NULL
                      OR (SELECT COUNT(*) FROM dbo.Team_Membership AS m
                          WHERE m.team_id = t.team_id AND m.invitation_status = 'Accepted') < 3
                      OR (SELECT COUNT(*) FROM dbo.Project_Bid AS b
                          WHERE b.team_id = t.team_id) < 3
                      OR (i.is_manual_override = 0
                          AND NOT EXISTS (SELECT 1 FROM dbo.Project_Bid AS b
                                          WHERE b.team_id = t.team_id AND b.proposal_id = i.proposal_id))))
        THROW 50004, 'Allocation rejected: it needs an advisor and a team of the same term with 3-5 members, 3-5 bids and a bid on this project (or a manual override).', 1;

    -- d) An advisor cannot supervise more active teams than the advising capacity allows.
    IF EXISTS (SELECT 1
               FROM dbo.[User] AS f
               WHERE f.user_id IN (SELECT i.advisor_user_id FROM inserted AS i WHERE i.status = 'Active')
                 AND f.advising_capacity < (SELECT COUNT(*)
                                            FROM dbo.Project_Proposal AS p
                                            WHERE p.advisor_user_id = f.user_id AND p.status = 'Active'))
        THROW 50005, 'The advising capacity of this faculty member would be exceeded.', 1;
END;
GO

-- 8.3 Team membership.
CREATE TRIGGER dbo.trg_Membership_Rules ON dbo.Team_Membership
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- a) At most one accepted team per student and academic year.
    IF EXISTS (SELECT m.student_id
               FROM dbo.Team_Membership AS m
               JOIN dbo.Team            AS t ON t.team_id = m.team_id
               JOIN dbo.Academic_Term   AS a ON a.term_id = t.term_id
               WHERE m.invitation_status = 'Accepted'
                 AND m.student_id IN (SELECT i.student_id FROM inserted AS i)
               GROUP BY m.student_id, a.academic_year
               HAVING COUNT(*) > 1)
        THROW 50006, 'A student can belong to only one team per academic year.', 1;

    -- b) A team that works on an active project cannot fall below three members.
    IF EXISTS (SELECT 1
               FROM deleted AS d
               JOIN dbo.Project_Proposal AS p ON p.assigned_team_id = d.team_id AND p.status = 'Active'
               WHERE (SELECT COUNT(*) FROM dbo.Team_Membership AS m
                      WHERE m.team_id = d.team_id AND m.invitation_status = 'Accepted') < 3)
        THROW 50007, 'A team with an active project must keep at least three members.', 1;
END;
GO

-- 8.4 Bids: only full teams, only approved projects of the same term, only before the deadline.
CREATE TRIGGER dbo.trg_Bid_Rules ON dbo.Project_Bid
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1
               FROM inserted AS i
               JOIN dbo.Team          AS t ON t.team_id = i.team_id
               JOIN dbo.Academic_Term AS a ON a.term_id = t.term_id
               WHERE i.updated_at > a.bidding_deadline)
        THROW 50008, 'The bidding deadline of this term has passed.', 1;

    IF EXISTS (SELECT 1
               FROM inserted AS i
               JOIN dbo.Team             AS t ON t.team_id = i.team_id
               JOIN dbo.Project_Proposal AS p ON p.proposal_id = i.proposal_id
               WHERE p.status <> 'Approved' OR p.term_id <> t.term_id)
        THROW 50009, 'Teams can only bid on approved, unallocated projects of their own term.', 1;

    IF EXISTS (SELECT 1
               FROM inserted AS i
               WHERE (SELECT COUNT(*) FROM dbo.Team_Membership AS m
                      WHERE m.team_id = i.team_id AND m.invitation_status = 'Accepted') < 3)
        THROW 50010, 'A team needs at least three accepted members before it can bid.', 1;
END;
GO

-- 8.5 Submissions: validates the uploader and calculates lateness from the milestone deadline.
--     Every started period of 24 hours counts as one full day overdue.
CREATE TRIGGER dbo.trg_Submission_Rules ON dbo.Submission
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1
               FROM inserted AS i
               JOIN dbo.Team      AS t ON t.team_id = i.team_id
               JOIN dbo.Milestone AS m ON m.milestone_id = i.milestone_id
               WHERE t.term_id <> m.term_id
                  OR NOT EXISTS (SELECT 1 FROM dbo.Project_Proposal AS p
                                 WHERE p.assigned_team_id = i.team_id)
                  OR NOT EXISTS (SELECT 1 FROM dbo.Team_Membership AS s
                                 WHERE s.team_id = i.team_id
                                   AND s.student_id = i.uploaded_by_student_id
                                   AND s.invitation_status = 'Accepted'))
        THROW 50011, 'A submission must come from an accepted member of an allocated team, for a milestone of the same term.', 1;

    -- Calculated for new rows and recalculated when the upload time, the milestone or the
    -- lateness columns change. A deadline that is extended later does not alter stored values.
    UPDATE s
    SET    s.is_late      = CASE WHEN x.days_late > 0 THEN 1 ELSE 0 END,
           s.days_overdue = x.days_late
    FROM dbo.Submission AS s
    JOIN (SELECT i.submission_id,
                 CASE WHEN i.submitted_at > m.hard_deadline
                      THEN CAST(CEILING(DATEDIFF(SECOND, m.hard_deadline, i.submitted_at) / 86400.0) AS INT)
                      ELSE 0
                 END AS days_late
          FROM inserted AS i
          JOIN dbo.Milestone AS m ON m.milestone_id = i.milestone_id
          LEFT JOIN deleted  AS d ON d.submission_id = i.submission_id
          WHERE d.submission_id IS NULL
             OR d.submitted_at <> i.submitted_at
             OR d.milestone_id <> i.milestone_id
             OR d.days_overdue <> i.days_overdue) AS x
      ON x.submission_id = s.submission_id
    WHERE s.days_overdue <> x.days_late;
END;
GO

-- 8.6 Only the project's own advisor and its primary liaison may grade a team.
CREATE TRIGGER dbo.trg_Evaluation_Evaluator ON dbo.Evaluation
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1
               FROM inserted AS i
               JOIN dbo.Submission       AS s ON s.submission_id = i.submission_id
               JOIN dbo.Project_Proposal AS p ON p.assigned_team_id = s.team_id
               WHERE (p.advisor_user_id IS NULL OR p.advisor_user_id <> i.evaluator_user_id)
                 AND NOT EXISTS (SELECT 1 FROM dbo.Project_Liaison AS l
                                 WHERE l.proposal_id = p.proposal_id
                                   AND l.liaison_user_id = i.evaluator_user_id
                                   AND l.is_primary_evaluator = 1))
        THROW 50012, 'Only the faculty advisor or the primary liaison of the project can evaluate this team.', 1;
END;
GO

-- 8.7 A score must fit its criterion: same milestone, same track, not above max_points.
CREATE TRIGGER dbo.trg_Score_Rules ON dbo.Evaluation_Score
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1
               FROM inserted AS i
               JOIN dbo.Rubric_Criterion AS c ON c.criterion_id  = i.criterion_id
               JOIN dbo.Evaluation       AS e ON e.evaluation_id = i.evaluation_id
               JOIN dbo.Submission       AS s ON s.submission_id = e.submission_id
               JOIN dbo.[User]           AS u ON u.user_id       = e.evaluator_user_id
               WHERE i.score > c.max_points
                  OR c.milestone_id <> s.milestone_id
                  OR c.evaluator_track <> CASE u.user_role WHEN 'Faculty' THEN 'Faculty' ELSE 'Industry' END)
        THROW 50013, 'The score exceeds the maximum points, or the criterion belongs to another milestone or evaluator track.', 1;
END;
GO

-- 8.8 Multipliers are only for accepted members of the evaluated team.
CREATE TRIGGER dbo.trg_Multiplier_Rules ON dbo.Student_Multiplier
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1
               FROM inserted AS i
               JOIN dbo.Evaluation AS e ON e.evaluation_id = i.evaluation_id
               JOIN dbo.Submission AS s ON s.submission_id = e.submission_id
               WHERE NOT EXISTS (SELECT 1 FROM dbo.Team_Membership AS m
                                 WHERE m.team_id = s.team_id
                                   AND m.student_id = i.student_id
                                   AND m.invitation_status = 'Accepted'))
        THROW 50014, 'A performance multiplier can only be given to an accepted member of the evaluated team.', 1;
END;
GO

PRINT 'CPIM schema created: 20 tables, 8 triggers.';
GO
