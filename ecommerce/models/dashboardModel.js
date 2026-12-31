const { query } = require("../config/database");

// Values must be in the same order as the SQL parameters:
// p_start_date, p_end_date, p_gender, p_product_type, p_status, p_age_group, p_sort_by, p_group_by
const getSaleOrderSummary = async (startDate, endDate, gender, productType, status, ageGroup, sortBy, groupBy) => {
  const result = await query(
    "SELECT * FROM get_sale_order_summary($1, $2, $3, $4, $5, $6, $7, $8)",
    [startDate, endDate, gender, productType, status, ageGroup, sortBy, groupBy]
  );
  return result.rows;
};

module.exports = { getSaleOrderSummary };
