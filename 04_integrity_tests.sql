/* =====================================================================================
   SE 307 Database Management Systems - Term Project Part 2
   File    : 04_integrity_tests.sql  (supporting script for the "Integrity Proof" chapter)
   Purpose : Tries to store invalid data and shows how the database reacts.
   Run     : after 01_schema.ddl and 02_seed_data.sql, as one batch.

   Every test runs in its own transaction that is always rolled back, so the data does not
   change. Tests 1 and 2 belong together: the 5th member of a team is accepted, the 6th is not.
   ===================================================================================== */
USE CPIM;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

DECLARE @result TABLE
(
    test_no        INT            NOT NULL,
    attempted_data VARCHAR(100)   NOT NULL,
    expected_rule  VARCHAR(40)    NOT NULL,
    outcome        VARCHAR(10)    NOT NULL,
    error_no       INT            NULL,
    error_text     NVARCHAR(2048) NULL
);

-- Test 1: Control: 5th member joins team Signal (4 members)
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.Team_Membership (team_id, student_id, invitation_status, seat_no, invited_at, responded_at)
    VALUES (3, 143, 'Accepted', 5, '2026-09-20 10:00:00', '2026-09-20 11:00:00');
    ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (1, 'Control: 5th member joins team Signal (4 members)', '(must succeed)', 'ACCEPTED', NULL, NULL);
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (1, 'Control: 5th member joins team Signal (4 members)', '(must succeed)', 'REJECTED', ERROR_NUMBER(), ERROR_MESSAGE());
END CATCH;

-- Test 2: 6th member joins team Quantix (seat 6)
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.Team_Membership (team_id, student_id, invitation_status, seat_no, invited_at, responded_at)
    VALUES (5, 143, 'Accepted', 6, '2026-09-20 10:00:00', '2026-09-20 11:00:00');
    ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (2, '6th member joins team Quantix (seat 6)', 'CK_Membership_SeatRange', 'ACCEPTED', NULL, NULL);
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (2, '6th member joins team Quantix (seat 6)', 'CK_Membership_SeatRange', 'REJECTED', ERROR_NUMBER(), ERROR_MESSAGE());
END CATCH;

-- Test 3: 6th member reuses seat 3 of team Quantix
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.Team_Membership (team_id, student_id, invitation_status, seat_no, invited_at, responded_at)
    VALUES (5, 143, 'Accepted', 3, '2026-09-20 10:00:00', '2026-09-20 11:00:00');
    ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (3, '6th member reuses seat 3 of team Quantix', 'UX_Membership_Seat', 'ACCEPTED', NULL, NULL);
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (3, '6th member reuses seat 3 of team Quantix', 'UX_Membership_Seat', 'REJECTED', ERROR_NUMBER(), ERROR_MESSAGE());
END CATCH;

-- Test 4: 6th member is accepted without a seat
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.Team_Membership (team_id, student_id, invitation_status, seat_no, invited_at, responded_at)
    VALUES (5, 143, 'Accepted', NULL, '2026-09-20 10:00:00', '2026-09-20 11:00:00');
    ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (4, '6th member is accepted without a seat', 'CK_Membership_SeatStatus', 'ACCEPTED', NULL, NULL);
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (4, '6th member is accepted without a seat', 'CK_Membership_SeatStatus', 'REJECTED', ERROR_NUMBER(), ERROR_MESSAGE());
END CATCH;

-- Test 5: Milestone criterion score of 120
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.Evaluation_Score SET score = 120 WHERE evaluation_id = 1 AND criterion_id = 1;
    ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (5, 'Milestone criterion score of 120', 'CK_Score_Range', 'ACCEPTED', NULL, NULL);
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (5, 'Milestone criterion score of 120', 'CK_Score_Range', 'REJECTED', ERROR_NUMBER(), ERROR_MESSAGE());
END CATCH;

-- Test 6: Negative milestone criterion score
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.Evaluation_Score SET score = -5 WHERE evaluation_id = 1 AND criterion_id = 1;
    ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (6, 'Negative milestone criterion score', 'CK_Score_Range', 'ACCEPTED', NULL, NULL);
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (6, 'Negative milestone criterion score', 'CK_Score_Range', 'REJECTED', ERROR_NUMBER(), ERROR_MESSAGE());
END CATCH;

-- Test 7: Proposal review score of 11 (scale 0-10)
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.Proposal_Review SET feasibility_score = 11 WHERE review_id = 1;
    ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (7, 'Proposal review score of 11 (scale 0-10)', 'CK_Review_Scores', 'ACCEPTED', NULL, NULL);
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (7, 'Proposal review score of 11 (scale 0-10)', 'CK_Review_Scores', 'REJECTED', ERROR_NUMBER(), ERROR_MESSAGE());
END CATCH;

-- Test 8: Bid with priority rank 0
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.Project_Bid (team_id, proposal_id, priority_rank, pitch_statement, updated_at)
    VALUES (10, 17, 0, 'Test pitch', '2026-12-20 10:00:00');
    ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (8, 'Bid with priority rank 0', 'CK_Bid_PriorityRank', 'ACCEPTED', NULL, NULL);
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (8, 'Bid with priority rank 0', 'CK_Bid_PriorityRank', 'REJECTED', ERROR_NUMBER(), ERROR_MESSAGE());
END CATCH;

-- Test 9: Two bids of one team with rank 1
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.Project_Bid (team_id, proposal_id, priority_rank, pitch_statement, updated_at)
    VALUES (10, 17, 1, 'Test pitch', '2026-12-20 10:00:00');
    ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (9, 'Two bids of one team with rank 1', 'UQ_Bid_RankPerTeam', 'ACCEPTED', NULL, NULL);
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (9, 'Two bids of one team with rank 1', 'UQ_Bid_RankPerTeam', 'REJECTED', ERROR_NUMBER(), ERROR_MESSAGE());
END CATCH;

-- Test 10: Track weights 70 + 40 = 110 percent
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.Milestone SET faculty_eval_weight_pct = 70 WHERE milestone_id = 7;
    ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (10, 'Track weights 70 + 40 = 110 percent', 'CK_Milestone_TrackWeights', 'ACCEPTED', NULL, NULL);
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (10, 'Track weights 70 + 40 = 110 percent', 'CK_Milestone_TrackWeights', 'REJECTED', ERROR_NUMBER(), ERROR_MESSAGE());
END CATCH;

-- Test 11: Student GPA of 4.50
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.[User] SET cumulative_gpa = 4.50 WHERE user_id = 101;
    ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (11, 'Student GPA of 4.50', 'CK_User_GPA', 'ACCEPTED', NULL, NULL);
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (11, 'Student GPA of 4.50', 'CK_User_GPA', 'REJECTED', ERROR_NUMBER(), ERROR_MESSAGE());
END CATCH;

-- Test 12: Red flag without risk notes
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.Evaluation SET risk_flag = 'Red', risk_notes = NULL WHERE evaluation_id = 1;
    ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (12, 'Red flag without risk notes', 'CK_Evaluation_RiskNotes', 'ACCEPTED', NULL, NULL);
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (12, 'Red flag without risk notes', 'CK_Evaluation_RiskNotes', 'REJECTED', ERROR_NUMBER(), ERROR_MESSAGE());
END CATCH;

-- Test 13: A student as project advisor
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.Project_Proposal SET advisor_user_id = 101 WHERE proposal_id = 4;
    ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (13, 'A student as project advisor', 'CK_Proposal_AdvisorIsFaculty', 'ACCEPTED', NULL, NULL);
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (13, 'A student as project advisor', 'CK_Proposal_AdvisorIsFaculty', 'REJECTED', ERROR_NUMBER(), ERROR_MESSAGE());
END CATCH;

-- Test 14: Unknown sponsorship tier
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.Company SET sponsorship_tier = 'Bronze' WHERE company_id = 1;
    ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (14, 'Unknown sponsorship tier', 'CK_Company_Tier', 'ACCEPTED', NULL, NULL);
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (14, 'Unknown sponsorship tier', 'CK_Company_Tier', 'REJECTED', ERROR_NUMBER(), ERROR_MESSAGE());
END CATCH;

-- Test 15: Deleting a company that has projects
BEGIN TRY
    BEGIN TRANSACTION;
    DELETE FROM dbo.Company WHERE company_id = 1;
    ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (15, 'Deleting a company that has projects', 'FK_User_Company / FK_Proposal_Company', 'ACCEPTED', NULL, NULL);
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (15, 'Deleting a company that has projects', 'FK_User_Company / FK_Proposal_Company', 'REJECTED', ERROR_NUMBER(), ERROR_MESSAGE());
END CATCH;

-- Test 16: Second project for team Signal
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.Project_Proposal
    SET status = 'Active', assigned_team_id = 3, advisor_user_id = 17, is_manual_override = 1,
        workspace_url = 'https://workspace.cpim-university.example/test', allocated_at = '2026-12-21 09:00:00'
    WHERE proposal_id = 11;
    ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (16, 'Second project for team Signal', 'UX_Proposal_AssignedTeam', 'ACCEPTED', NULL, NULL);
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (16, 'Second project for team Signal', 'UX_Proposal_AssignedTeam', 'REJECTED', ERROR_NUMBER(), ERROR_MESSAGE());
END CATCH;

-- Test 17: 3rd team for an advisor with capacity 2
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.Project_Proposal SET advisor_user_id = 12 WHERE proposal_id = 7;
    ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (17, '3rd team for an advisor with capacity 2', 'trg_Proposal_Rules (50005)', 'ACCEPTED', NULL, NULL);
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (17, '3rd team for an advisor with capacity 2', 'trg_Proposal_Rules (50005)', 'REJECTED', ERROR_NUMBER(), ERROR_MESSAGE());
END CATCH;

-- Test 18: Bid changed after the bidding deadline
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.Project_Bid SET updated_at = '2026-10-03 08:00:00' WHERE team_id = 3 AND proposal_id = 7;
    ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (18, 'Bid changed after the bidding deadline', 'trg_Bid_Rules (50008)', 'ACCEPTED', NULL, NULL);
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (18, 'Bid changed after the bidding deadline', 'trg_Bid_Rules (50008)', 'REJECTED', ERROR_NUMBER(), ERROR_MESSAGE());
END CATCH;

-- Test 19: Student in two teams of the same year
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.Team_Membership (team_id, student_id, invitation_status, seat_no, invited_at, responded_at)
    VALUES (4, 108, 'Accepted', 4, '2026-09-20 10:00:00', '2026-09-20 11:00:00');
    ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (19, 'Student in two teams of the same year', 'trg_Membership_Rules (50006)', 'ACCEPTED', NULL, NULL);
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (19, 'Student in two teams of the same year', 'trg_Membership_Rules (50006)', 'REJECTED', ERROR_NUMBER(), ERROR_MESSAGE());
END CATCH;

-- Test 20: Score of 60 where the criterion allows 50
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.Evaluation_Score SET score = 60 WHERE evaluation_id = 1 AND criterion_id = 1;
    ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (20, 'Score of 60 where the criterion allows 50', 'trg_Score_Rules (50013)', 'ACCEPTED', NULL, NULL);
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    INSERT INTO @result VALUES (20, 'Score of 60 where the criterion allows 50', 'trg_Score_Rules (50013)', 'REJECTED', ERROR_NUMBER(), ERROR_MESSAGE());
END CATCH;

SELECT test_no, attempted_data, expected_rule, outcome, error_no, error_text
FROM @result
ORDER BY test_no;
GO
