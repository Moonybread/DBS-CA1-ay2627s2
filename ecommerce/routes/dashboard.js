const express = require("express");
const router = express.Router();
const dashboardController = require("../controllers/dashboardController");
const { verifyToken, verifyAdmin } = require("../middleware/auth");

// verifyToken: must be logged in. verifyAdmin: must be role 1 (admin).
router.get("/salesOrderSummary", verifyToken, verifyAdmin, dashboardController.getSaleOrderSummary);

module.exports = router;
