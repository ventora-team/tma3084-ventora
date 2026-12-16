-- Staff can edit all menu fields (decision 16 Dec 2026).
-- Points stay with owner and admin through protect_product_points.
-- Price gets its own owner and admin guard when the price column is added.
DROP TRIGGER IF EXISTS guard_product_update ON public.products;