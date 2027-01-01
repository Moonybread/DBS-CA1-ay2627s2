const commentModel = require("../models/commentModel");

// Sends the procedure's RAISE EXCEPTION message (SQLSTATE P0001) to the page,
// and hides any other database error behind a generic message.
const handleError = (res, err) => {
  console.error(err);
  if (err.code === "P0001") {
    return res.status(400).json({ success: false, message: err.message });
  }
  res.status(500).json({ success: false, message: "Server error." });
};

// GET /api/comment/retrieve/:reviewId
const getComments = async (req, res) => {
  try {
    const { reviewId } = req.params; // the :reviewId part of the URL
    const comments = await commentModel.getComments(reviewId);
    res.json({ success: true, comments });
  } catch (err) {
    handleError(res, err);
  }
};

// POST /api/comment/create   body: { reviewId, commentText, parentCommentId }
const createComment = async (req, res) => {
  try {
    const memberId = req.user.id;
    const { reviewId, commentText, parentCommentId } = req.body;
    await commentModel.createComment(reviewId, memberId, commentText, parentCommentId ?? null);
    res.json({ success: true, message: parentCommentId ? "Reply posted." : "Comment posted." });
  } catch (err) {
    handleError(res, err);
  }
};

// DELETE /api/comment/delete   body: { commentId }
const deleteComment = async (req, res) => {
  try {
    const memberId = req.user.id;
    const { commentId } = req.body;
    await commentModel.deleteComment(commentId, memberId);
    res.json({ success: true, message: "Comment deleted." });
  } catch (err) {
    handleError(res, err);
  }
};

module.exports = { getComments, createComment, deleteComment };
