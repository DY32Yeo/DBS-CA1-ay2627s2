const reviewModel = require("../models/reviewModel");

// err.message is the RAISE EXCEPTION message from the database

const createReview = async (req, res) => {
  const { productId, rating, reviewText } = req.body;
  try {
    await reviewModel.createReview(req.user.id, productId, rating, reviewText);
    res.status(201).json({ success: true, message: "Review created." });
  } catch (err) {
    console.error(err);
    res.status(400).json({ success: false, message: err.message });
  }
};

const getReviews = async (req, res) => {
  try {
    const reviews = await reviewModel.getReviews(req.user.id);
    res.json({ success: true, reviews });
  } catch (err) {
    console.error(err);
    res.status(400).json({ success: false, message: err.message });
  }
};

const updateReview = async (req, res) => {
  const { id } = req.params;
  const { rating, reviewText } = req.body;
  try {
    await reviewModel.updateReview(id, req.user.id, rating, reviewText);
    res.json({ success: true, message: "Review updated." });
  } catch (err) {
    console.error(err);
    res.status(400).json({ success: false, message: err.message });
  }
};

const deleteReview = async (req, res) => {
  const { id } = req.params;
  try {
    await reviewModel.deleteReview(id, req.user.id);
    res.json({ success: true, message: "Review deleted." });
  } catch (err) {
    console.error(err);
    res.status(400).json({ success: false, message: err.message });
  }
};

module.exports = { createReview, getReviews, updateReview, deleteReview };
