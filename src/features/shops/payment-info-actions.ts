'use server';

import { revalidatePath } from 'next/cache';
import { redirect } from 'next/navigation';
import { z } from 'zod';
import { SHOP_LINK_PATTERN } from '@/features/storefront/view';
import { createSupabaseServerClient } from '@/lib/supabase/server';
import { cleanInstructions, instructionsTooLong } from './payment-instructions';

const instructionsSchema = z.object({
  shopId: z.string().uuid(),
  slug: z.string().regex(SHOP_LINK_PATTERN),
  text: z.string().max(3000),
});

/*
 * Saves where buyers should send M-Pesa. This only asks. The database function
 * decides, and it refuses everybody except the owner. An empty text removes it.
 */
export async function setPaymentInstructionsAction(formData: FormData): Promise<void> {
  const parsed = instructionsSchema.safeParse({
    shopId: formData.get('shopId'),
    slug: formData.get('slug'),
    text: String(formData.get('text') ?? ''),
  });
  if (!parsed.success) {
    redirect('/dashboard');
  }
  const { shopId, slug } = parsed.data;
  const text = cleanInstructions(parsed.data.text);

  if (instructionsTooLong(text)) {
    redirect(`/dashboard/payment-info/${slug}?problem=long`);
  }

  const supabase = await createSupabaseServerClient();
  const { data: userData } = await supabase.auth.getUser();
  if (!userData.user) {
    redirect('/login');
  }

  const { error } = await supabase.rpc('set_shop_payment_instructions', {
    target_shop_id: shopId,
    new_text: text,
  });
  if (error) {
    console.error('set_shop_payment_instructions failed', error.code);
    redirect(`/dashboard/payment-info/${slug}?problem=1`);
  }

  revalidatePath('/order');
  redirect(`/dashboard/payment-info/${slug}?saved=1`);
}
