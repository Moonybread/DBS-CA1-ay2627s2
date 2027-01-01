const { query } = require("../config/database");

// get_comments(p_review_id) is a FUNCTION -> SELECT * FROM, return the rows (the comment tree)
const getComments = async (reviewId) => {
  const result = await query("SELECT * FROM get_comments($1)", [reviewId]);
  return result.rows;
};

// create_comment(p_review_id, p_member_id, p_comment_text, p_parent_comment_id)
// parentCommentId is null for a top-level comment
const createComment = async (reviewId, memberId, commentText, parentCommentId) => {
  await query("CALL create_comment($1, $2, $3, $4)", [reviewId, memberId, commentText, parentCommentId]);
};

// delete_comment(p_comment_id, p_member_id)
const deleteComment = async (commentId, memberId) => {
  await query("CALL delete_comment($1, $2)", [commentId, memberId]);
};

module.exports = { getComments, createComment, deleteComment };
