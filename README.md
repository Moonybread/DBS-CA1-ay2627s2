# ST0525 DBS CA1 – Stainless Steel Bottle Shop

An online shop built with **Node.js / Express** and **PostgreSQL**. On top of the given starter code, this project adds three features. All their validation, rules and retrieval logic are in **PostgreSQL stored procedures and functions**; the back end and front end only call them and show their results.

1. **Review management:** members review products they have bought (completed orders only): create, view, edit and delete.
2. **Comment management:** members comment on reviews on the product page, with **nested replies** to any depth.
3. **Admin dashboard:** a sales order summary with filtering, sorting, grouping, totals and CSV export.

---

## Prerequisites

| Software | Version used |
|---|---|
| [Node.js](https://nodejs.org/) | 22 (18 or later should work) |
| [PostgreSQL](https://www.postgresql.org/download/) | 18 (14 or later should work) |
| pgAdmin 4 (or `psql`) | to run the SQL files |

---

## Setup

### 1. Get the code
```bash
git clone https://github.com/Moonybread/DBS-CA1-ay2627s2.git
cd DBS-CA1-ay2627s2/ecommerce
npm install
```

### 2. Create the database
In pgAdmin, create an empty database named **`ecommerce`**. Then open the Query Tool on it and run these files from the `ecommerce` folder **in this order**:

| # | File | What it does |
|---|---|---|
| 1 | `CreateDbTable.sql` | the 5 starter tables (member, member_role, product, sale_order, sale_order_item) |
| 2 | `SeedData.sql` | sample members, products and orders |
| 3 | `CreateReviewComment.sql` | the new `review` and `comment` tables, constraints and indexes |
| 4 | `review_procedures.sql` | `create_review`, `update_review`, `delete_review`, `get_reviews` |
| 5 | `comment_procedures.sql` | `create_comment`, `delete_comment`, `get_comments` |
| 6 | `dashboard_function.sql` | `get_sale_order_summary` |

> ⚠️ `CreateReviewComment.sql` starts with `DROP TABLE` for the review and comment tables. Running it again deletes all reviews and comments.

**Alternative:** restore the full database backup (from `*_Db.zip`) instead of steps 1–6. `functions_&_stored_procedures.sql` in the repository root contains an export of all the procedures and functions.

### 3. Configure `.env`
Edit `ecommerce/.env` to match your PostgreSQL setup:
```env
PORT=3000
DB_HOST=localhost
DB_PORT=5432
DB_USER=postgres
DB_PASSWORD=<your PostgreSQL password>
DB_NAME=ecommerce
JWT_SECRET=<any long random string>
JWT_EXPIRES_IN=24h
```

### 4. Run
```bash
npm start        # or: npm run dev   (restarts automatically on changes, using nodemon)
```
Open **http://localhost:3000** and you'll see the login page.

---

## Test accounts
All seeded accounts use the password **`Password1!`**.

| Username | Role | Use it to test |
|---|---|---|
| `admin` | Admin | the sales order summary dashboard |
| `johnsmith` | Member | reviews (has completed orders), comments |
| `janetaylor` | Member | commenting on and replying to another member's review |

You can only review a product that is in one of **your COMPLETED orders**.

---

## Pages

| URL | Feature |
|---|---|
| `/auth/login`, `/auth/register` | login / register (starter) |
| `/product/retrieve` | product list. **Reviews & Comments** on each product shows its reviews and nested comments: comment, reply, delete your own |
| `/review/create` | write a review (product, 1–5 stars, text) |
| `/review/retrieve/all` | My Reviews: list of your reviews, with Edit / Delete |
| `/review/update` | edit a review |
| `/review/delete` | confirm deleting a review (its comments are deleted too) |
| `/admin/dashboard/salesOrderSummary` | admin only: filters, sorting, grouping, stat cards, CSV export |

> Tip: the seed orders are from **Jan–May 2025**. Set the dashboard dates to e.g. 2025-01-01 → 2025-06-30 to see data.

---

## API endpoints
All endpoints need `Authorization: Bearer <token>` (from login). The member id is always taken from the token, never from the request body.

| Method | Endpoint | Calls |
|---|---|---|
| POST | `/api/review/create` | `CALL create_review` |
| GET | `/api/review/retrieve/all` | `SELECT * FROM get_reviews` |
| PUT | `/api/review/update` | `CALL update_review` |
| DELETE | `/api/review/delete` | `CALL delete_review` |
| GET | `/api/comment/retrieve/:reviewId` | `SELECT * FROM get_comments` |
| POST | `/api/comment/create` | `CALL create_comment` |
| DELETE | `/api/comment/delete` | `CALL delete_comment` |
| GET | `/api/admin/dashboard/salesOrderSummary` | `SELECT * FROM get_sale_order_summary` (admin only) |

Errors raised by the procedures (`RAISE EXCEPTION`, SQLSTATE `P0001`) are returned as **HTTP 400** with the procedure's message, which the page displays. Other errors return a generic **500**.

---

## Database objects

### Tables added
- **`review`:** one review per member per product (`UNIQUE`), rating required and 1–5 (`CHECK`).
- **`comment`:** `parent_comment_id` references `comment(id)`, which allows nested replies. `ON DELETE CASCADE` deletes a review's comments and a comment's replies.
- Indexes on the foreign keys used for lookups: `review(product_id)`, `comment(review_id)`, `comment(parent_comment_id)`.

The 5 starter tables are **not modified**.

### Procedures and functions

| Name | Type | Main rules / logic |
|---|---|---|
| `create_review` | procedure | product chosen and exists; member has a COMPLETED order with it; rating 1–5; text ≤ 2000; not already reviewed |
| `update_review` | procedure | review exists and belongs to the member; rating 1–5; text ≤ 2000; sets `updated_at` |
| `delete_review` | procedure | review exists and belongs to the member; comments cascade |
| `get_reviews` | function | the member's reviews with product names, newest first |
| `create_comment` | procedure | review exists; text not blank and ≤ 500; authors can't comment top-level on their own review (they can reply); a reply's parent must be on the same review |
| `delete_comment` | procedure | comment exists and belongs to the member; replies cascade |
| `get_comments` | function | **recursive CTE** returning the comment tree with a `depth` for each comment |
| `get_sale_order_summary` | function | joins member, sale_order, sale_order_item and product. Optional filters (dates, gender, product type, status, age group), sorting (date, total, customer, status) and grouping (product type, gender, status, age group, month, or `all` for overall totals), with order and customer counts, sums and average order value |

Example calls:
```sql
CALL create_review(2, 1, 5, 'Keeps drinks cold all day!');
SELECT * FROM get_comments(1);
SELECT * FROM get_sale_order_summary('2025-01-01', '2025-06-30', 'F', NULL, 'COMPLETED', NULL, 'total_amount', NULL);
SELECT * FROM get_sale_order_summary(NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'product_type');
```

---

## Assumptions
- A sale item's price is the product's current `unit_price`, because `sale_order_item` has no price column and the starter tables must not be changed.
- Dashboard totals include all order statuses unless a status filter is chosen. Use `COMPLETED` for actual revenue.
- Age groups are worked out from the member's date of birth relative to today.
- Orders with no items have nothing to summarise, so they don't appear in the dashboard.
- A member can review each product once; to change it, they edit the existing review.
- The starter `config/database.js` was fixed so that date values are kept when column names are converted to camelCase (they were previously turned into `{}`).

---

## Project structure
```
ecommerce/
├── app.js                  # Express app, routes, page serving
├── config/database.js      # PostgreSQL pool + snake_case → camelCase conversion
├── middleware/auth.js      # verifyToken (JWT), verifyAdmin
├── routes/                 # auth, products, reviews, comments, dashboard
├── controllers/            # read the request, call the model, send the response
├── models/                 # call the stored procedures / functions
├── public/                 # HTML, CSS and JavaScript for each page
└── *.sql                   # table, procedure and function scripts (see Setup)
```
