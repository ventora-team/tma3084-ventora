-- Only owners and admins can change the low stock level.
-- Staff can still change unit (decision 16 Dec 2026).
CREATE OR REPLACE FUNCTION public.protect_product_low_stock()
  RETURNS TRIGGER
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO ''
  AS $function$
BEGIN
    IF NEW.low_stock_level IS DISTINCT FROM OLD.low_stock_level
       AND NOT public.is_owner()
    THEN
        RAISE EXCEPTION 'Only owners and admins can change the low stock level.';
    END IF;

    RETURN NEW;
END;
$function$;

CREATE TRIGGER protect_product_low_stock_trigger
  BEFORE UPDATE ON public.products
  FOR EACH ROW
  EXECUTE FUNCTION public.protect_product_low_stock();