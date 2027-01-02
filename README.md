# HydroMax Shop (ST0525 DBS CA1)

HydroMax Shop is an online shop for water bottles, built with Node.js, Express and PostgreSQL. I added three features to the starter code:

- Members can create, view, update and delete their own reviews.
- Members can comment on reviews and reply to other comments, on the page for each product.
- Admins have a dashboard that filters, sorts and groups the sales orders.

The rules and error messages are in the stored procedures and functions, so they work the same way in the app and in pgAdmin.

## What you need

- Node.js
- PostgreSQL with pgAdmin

## Setting up the database

Create a database called `ecommerce` in pgAdmin. Then open the Query Tool on it and run these files from the `ecommerce` folder, in this order:

1. `CreateDbTable.sql` (the 5 original tables)
2. `SeedData.sql` (members, products and orders)
3. `sql/review_comment_tables.sql` (the `review` and `comment` tables)
4. `sql/review_comment_seed.sql` (sample reviews and comments)
5. `sql/review_procedures.sql`
6. `sql/comment_procedures.sql`
7. `sql/dashboard_function.sql`

To start again with clean data, run all 7 files again. This deletes any reviews and comments you added.

## Running the app

1. In `ecommerce/.env`, change `DB_USER` and `DB_PASSWORD` to your own PostgreSQL login.

2. In a terminal, go into the `ecommerce` folder and run:

   ```
   npm install
   npm start
   ```

3. Open http://localhost:3000 in your browser.

## Test accounts

In my database backup, every account uses the password `Password1!`.

| Username | Role |
|---|---|
| `admin` | Admin |
| `johnsmith` | Member |
| `janetaylor` | Member |

## Things to try

### Reviews

Log in as `johnsmith` and click Write a Review on HydroMax Pro 1 Litre. It saves because he has a completed order for it. HydroMax Insulated 750ml gives an error, because he has not bought it. He can update or delete his reviews under My Reviews.

### Comments

Click View Reviews on HydroMax Classic 500ml. `johnsmith` wrote the review there, so he can reply to comments but gets an error if he posts a new one. Log in as `janetaylor` to post a new comment.

If you delete a comment that has replies, the replies stay and the comment shows as "This comment was deleted."

### Dashboard

Log in as `admin` and click Search. Use Group By to see totals for each product, customer or age group. Minimum Spent only works when Group By is used. Export CSV saves whatever is in the table.

## Procedures and functions

| Name | Type | Used for |
|---|---|---|
| `create_review` | Procedure | Adding a review |
| `update_review` | Procedure | Changing your own review |
| `delete_review` | Procedure | Deleting your own review and its comments |
| `get_reviews` | Function | Listing a member's reviews |
| `create_comment` | Procedure | Adding a comment or reply |
| `get_comments` | Function | Listing the comments on a review |
| `delete_comment` | Procedure | Deleting your own comment |
| `get_sale_order_summary` | Function | Dashboard totals and grouped results |
| `get_sale_order_items` | Function | Dashboard rows for each order item |
| `get_age_group` | Function | Working out a member's age group |

Each one has an example call above it in its SQL file. `functions_&_stored_procedures.sql` is the pgAdmin export of the same functions and procedures, so you don't need to run it.

## Folders

Everything is inside `ecommerce`:

- `routes`, `controllers` and `models` handle the API requests and call the database
- `middleware` checks the login token and the admin role
- `public` has the HTML, CSS and JavaScript for each page
- `sql` has my tables, seed data, procedures and functions
