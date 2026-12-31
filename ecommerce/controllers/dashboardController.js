const dashboardModel = require("../models/dashboardModel");

// GET /api/admin/dashboard/salesOrderSummary?startDate=&endDate=&productType=&gender=&status=&ageGroup=&sortBy=&groupBy=
// A filter that is not in the URL is undefined, which becomes NULL in SQL (= no filter).
const getSaleOrderSummary = async (req, res) => {
  try {
    const { startDate, endDate, productType, gender, status, ageGroup, sortBy, groupBy } = req.query;
    const data = await dashboardModel.getSaleOrderSummary(
      startDate, endDate, gender, productType, status, ageGroup, sortBy, groupBy
    );
    res.json({ success: true, data });
  } catch (err) {
    console.error(err);
    if (err.code === "P0001") {
      return res.status(400).json({ success: false, message: err.message });
    }
    res.status(500).json({ success: false, message: "Server error." });
  }
};

module.exports = { getSaleOrderSummary };
