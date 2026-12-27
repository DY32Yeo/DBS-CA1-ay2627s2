const commentModel = require("../models/commentModel");

// parentCommentId is null for a top-level comment
const createComment = async (req, res) => {
  const { reviewId, parentCommentId, commentText } = req.body;
  try {
    await commentModel.createComment(req.user.id, reviewId, parentCommentId, commentText);
    res.status(201).json({ success: true, message: "Comment created." });
  } catch (err) {
    console.error(err);
    res.status(400).json({ success: false, message: err.message });
  }
};

const getComments = async (req, res) => {
  const { reviewId } = req.params;
  try {
    const comments = await commentModel.getComments(reviewId);
    res.json({ success: true, comments });
  } catch (err) {
    console.error(err);
    res.status(400).json({ success: false, message: err.message });
  }
};

const deleteComment = async (req, res) => {
  const { id } = req.params;
  try {
    await commentModel.deleteComment(id, req.user.id);
    res.json({ success: true, message: "Comment deleted." });
  } catch (err) {
    console.error(err);
    res.status(400).json({ success: false, message: err.message });
  }
};

module.exports = { createComment, getComments, deleteComment };
