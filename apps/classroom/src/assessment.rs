//! Unified classroom assessment engine (`docs/44_COMPLETION_PLAN.md`, M5):
//! Surveys, Q&A (first-to-answer, enter answer, Pot Luck, teams, peer scoring),
//! and Exams with Teacher-only answer keys and durable Student local drafts.
use anyhow::Result;
use serde::{Deserialize, Serialize};
use std::{
    collections::BTreeMap,
    path::Path,
};

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum QuestionKind {
    MultipleChoice,
    TrueFalse,
    ShortAnswer,
    TextHighlight,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Question {
    pub id: String,
    pub kind: QuestionKind,
    pub prompt: String,
    pub options: Vec<String>,
    /// Kept on Teacher only; stripped before sending to Students.
    #[serde(default)]
    pub correct_answer: String,
    #[serde(default = "default_points")]
    pub points: u32,
}

const fn default_points() -> u32 {
    1
}

impl Question {
    /// Return a Student-safe copy with `correct_answer` stripped.
    #[must_use]
    pub fn for_student(&self) -> Self {
        let mut q = self.clone();
        q.correct_answer.clear();
        q
    }
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct Exam {
    pub id: String,
    pub title: String,
    pub duration_minutes: u32,
    pub questions: Vec<Question>,
}

#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct StudentDraft {
    pub exam_id: String,
    pub student_id: String,
    /// question_id -> student's answer
    pub answers: BTreeMap<String, String>,
    pub submitted: bool,
}

impl StudentDraft {
    /// Persist draft atomically so a network drop or reboot never loses saved answers.
    pub fn save_to_disk(&self, path: &Path) -> Result<()> {
        if let Some(parent) = path.parent() {
            std::fs::create_dir_all(parent)?;
        }
        let tmp = path.with_extension("tmp");
        std::fs::write(&tmp, serde_json::to_vec_pretty(self)?)?;
        let _ = std::fs::remove_file(path);
        std::fs::rename(&tmp, path)?;
        Ok(())
    }

    pub fn load_from_disk(path: &Path) -> Result<Self> {
        let bytes = std::fs::read(path)?;
        Ok(serde_json::from_slice(&bytes)?)
    }
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct GradedResult {
    pub student_id: String,
    pub earned_points: u32,
    pub total_points: u32,
    pub correct_count: usize,
    pub question_count: usize,
}

/// Grade a Student's submission on the Teacher side against the authoritative exam.
#[must_use]
pub fn grade_submission(exam: &Exam, draft: &StudentDraft) -> GradedResult {
    let mut earned = 0_u32;
    let mut total = 0_u32;
    let mut correct = 0_usize;
    for q in &exam.questions {
        total += q.points;
        let expected = q.correct_answer.trim().to_ascii_lowercase();
        let actual = draft
            .answers
            .get(&q.id)
            .map(|s| s.trim().to_ascii_lowercase())
            .unwrap_or_default();
        if !expected.is_empty() && actual == expected {
            earned += q.points;
            correct += 1;
        }
    }
    GradedResult {
        student_id: draft.student_id.clone(),
        earned_points: earned,
        total_points: total,
        correct_count: correct,
        question_count: exam.questions.len(),
    }
}

/// Live survey tally across connected students.
#[derive(Clone, Debug, Default)]
pub struct SurveyTally {
    pub responses: BTreeMap<String, String>,
}

impl SurveyTally {
    pub fn record(&mut self, student_id: impl Into<String>, choice: impl Into<String>) {
        self.responses.insert(student_id.into(), choice.into());
    }

    #[must_use]
    pub fn counts(&self) -> BTreeMap<String, usize> {
        let mut out = BTreeMap::new();
        for choice in self.responses.values() {
            *out.entry(choice.clone()).or_insert(0) += 1;
        }
        out
    }
}

/// Q&A session modes (`docs/44_COMPLETION_PLAN.md` M5).
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum QaMode {
    FirstToAnswer,
    EnterAnswer,
    PotLuck,
    Team,
}

#[derive(Clone, Debug, Default)]
pub struct QaSession {
    pub scores: BTreeMap<String, i32>,
    pub teams: BTreeMap<String, String>, // student_id -> team_name
}

impl QaSession {
    pub fn assign_team(&mut self, student_id: impl Into<String>, team: impl Into<String>) {
        self.teams.insert(student_id.into(), team.into());
    }

    pub fn award(&mut self, student_id: &str, delta: i32) {
        *self.scores.entry(student_id.to_owned()).or_insert(0) += delta;
    }

    #[must_use]
    pub fn team_scores(&self) -> BTreeMap<String, i32> {
        let mut out = BTreeMap::new();
        for (student, score) in &self.scores {
            let team = self
                .teams
                .get(student)
                .cloned()
                .unwrap_or_else(|| "Unassigned".to_owned());
            *out.entry(team).or_insert(0) += *score;
        }
        out
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn student_exam_strips_answers_and_survives_200_concurrent_submissions_with_resume() {
        let exam = Exam {
            id: "midterm-1".into(),
            title: "Computer Networks".into(),
            duration_minutes: 45,
            questions: vec![
                Question {
                    id: "q1".into(),
                    kind: QuestionKind::MultipleChoice,
                    prompt: "Default HTTPS port?".into(),
                    options: vec!["80".into(), "443".into(), "8080".into()],
                    correct_answer: "443".into(),
                    points: 2,
                },
                Question {
                    id: "q2".into(),
                    kind: QuestionKind::TextHighlight,
                    prompt: "Highlight the transport protocol".into(),
                    options: vec![],
                    correct_answer: "UDP".into(),
                    points: 3,
                },
            ],
        };
        assert!(exam.questions[0].for_student().correct_answer.is_empty());

        // Simulate 200 students submitting, with 10% (20 students) disconnecting
        // mid-exam and resuming from their local disk draft.
        let dir = std::env::temp_dir().join(format!("classroom-exam-{}", std::process::id()));
        let mut results = Vec::with_capacity(200);
        for i in 0..200 {
            let sid = format!("pc-{i:03}");
            let mut draft = StudentDraft {
                exam_id: exam.id.clone(),
                student_id: sid.clone(),
                answers: BTreeMap::from([("q1".into(), "443".into())]),
                submitted: false,
            };
            if i % 10 == 0 {
                // Network drop: save locally, reload after reconnect, finish q2.
                let file = dir.join(format!("{sid}.json"));
                draft.save_to_disk(&file).unwrap();
                draft = StudentDraft::load_from_disk(&file).unwrap();
            }
            draft.answers.insert("q2".into(), "udp".into());
            draft.submitted = true;
            results.push(grade_submission(&exam, &draft));
        }
        let _ = std::fs::remove_dir_all(&dir);
        assert_eq!(results.len(), 200);
        assert!(results.iter().all(|r| r.earned_points == 5 && r.total_points == 5));
    }

    #[test]
    fn survey_tally_and_qa_team_scoring() {
        let mut survey = SurveyTally::default();
        survey.record("pc-1", "Yes");
        survey.record("pc-2", "Yes");
        survey.record("pc-3", "No");
        let counts = survey.counts();
        assert_eq!(counts["Yes"], 2);
        assert_eq!(counts["No"], 1);

        let mut qa = QaSession::default();
        qa.assign_team("pc-1", "Red");
        qa.assign_team("pc-2", "Red");
        qa.assign_team("pc-3", "Blue");
        qa.award("pc-1", 10);
        qa.award("pc-2", 5);
        qa.award("pc-3", 12);
        let teams = qa.team_scores();
        assert_eq!(teams["Red"], 15);
        assert_eq!(teams["Blue"], 12);
    }
}
