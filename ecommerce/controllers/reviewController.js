const reviewModel = require("../models/reviewModel");

const createReview = async (req, res) => {
  try {
    const memberId = req.user.id;
    const { productId, rating, reviewText } = req.body;
    await reviewModel.createReview(memberId, productId, rating, reviewText);
    res.json({ success: true, message: "Review created." });
  } catch (err) {
    console.error(err);
    if (err.code === "P0001") {
      return res.status(400).json({ success: false, message: err.message });
    }
    res.status(500).json({ success: false, message: "Server error." });
  }
};

const getReviews = async (req, res) => {
  try {
    const memberId = req.user.id;
    const reviews = await reviewModel.getReviews(memberId);
    res.json({ success: true, reviews });
  } catch (err) {
    console.error(err);
    if (err.code === "P0001") {
      return res.status(400).json({ success: false, message: err.message });
    }
    res.status(500).json({ success: false, message: "Server error." });
  }
};

const updateReview = async (req, res) => {
  try {
    const memberId = req.user.id;
    const { reviewId, rating, reviewText } = req.body;
    await reviewModel.updateReview(reviewId, memberId, rating, reviewText);
    res.json({ success: true, message: "Review updated." });
  } catch (err) {
    console.error(err);
    if (err.code === "P0001") {
      return res.status(400).json({ success: false, message: err.message });
    }
    res.status(500).json({ success: false, message: "Server error." });
  }
};

const deleteReview = async (req, res) => {
  try {
    const memberId = req.user.id;
    const { reviewId } = req.body;
    await reviewModel.deleteReview(reviewId, memberId);
    res.json({ success: true, message: "Review deleted." });
  } catch (err) {
    console.error(err);
    if (err.code === "P0001") {
      return res.status(400).json({ success: false, message: err.message });
    }
    res.status(500).json({ success: false, message: "Server error." });
  }
};

module.exports = {
  createReview,
  getReviews,
  updateReview,
  deleteReview,
};
