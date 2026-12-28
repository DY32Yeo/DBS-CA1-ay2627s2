const express = require("express");
const router = express.Router();
const adminController = require("../controllers/adminController");
const { verifyToken, verifyAdmin } = require("../middleware/auth");

router.get("/salesOrderSummary", verifyToken, verifyAdmin, adminController.getSalesOrderSummary);

module.exports = router;
