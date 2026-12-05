# frozen_string_literal: true

get 'organization_tree', to: 'organization_tree#index'
get 'organization_tree/employees/:id/direct_reports', to: 'organization_tree#direct_reports',
                                                      as: 'organization_tree_direct_reports'
get 'organization_tree/employees/:id/tasks', to: 'organization_tree#tasks', as: 'organization_tree_tasks'
